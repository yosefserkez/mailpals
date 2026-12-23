require "test_helper"

# /questions, and the way from a page of questions to a club that uses them.
class QuestionPacksTest < ActionDispatch::IntegrationTest
  PACK = QuestionPack["grandparents"]

  test "the index links every pack once, the family one to its guide" do
    get question_packs_path
    assert_response :success
    QuestionPack.published.each { |pack| assert_select "a[href=?]", question_pack_path(pack), count: 1 }
    assert_select "a[href=?]", guide_path("family-newsletter-questions")
  end

  test "a pack page shows every question and starts a club with them" do
    QuestionPack.published.each do |pack|
      get question_pack_path(pack)
      assert_response :success
      assert_equal pack.prompts, css_select("[data-question]").map { it.text.strip }
      assert_select "a.button[href=?]", sign_up_path(questions: pack.slug), text: "Start a club with these"
      assert_select "a[href=?]", question_packs_path
      (QuestionPack.published - [ pack ]).each { |other| assert_select "a[href=?]", question_pack_path(other) }
    end
  end

  test "the structured data lists what the page shows" do
    get question_pack_path(PACK)
    page, breadcrumbs = JSON.parse(css_select("script[type='application/ld+json']").first.text).fetch("@graph")
    assert_equal [ "WebPage", PACK.title ], page.values_at("@type", "name")
    assert_equal PACK.prompts, page["mainEntity"]["itemListElement"].pluck("name")
    assert_equal "BreadcrumbList", breadcrumbs["@type"]
  end

  test "the family guide starts a club with its own questions" do
    get guide_path("family-newsletter-questions")
    assert_equal QuestionPack["family"].prompts, css_select("[data-question]").map { it.text.strip }
    assert_select "a.button[href=?]", sign_up_path(questions: "family")
  end

  test "an unknown pack is not found, and the family pack lives at its guide" do
    %w[nope family].each do |slug|
      get "/questions/#{slug}"
      assert_response :not_found
    end
  end

  test "signed in, the pack goes straight to the new club form" do
    sign_in_as users(:alice)
    get question_pack_path(PACK)
    assert_select "a.button[href=?]", new_club_path(questions: PACK.slug)
    get sign_up_path(questions: PACK.slug)
    assert_redirected_to new_club_path(questions: PACK.slug)
  end

  test "from a pack page through sign-up and the verify link to a club with those questions" do
    Question.delete_all
    get question_pack_path(PACK)
    get css_select("a.button").first["href"]
    assert_response :success
    # A typo first: the pack is still there on the second try.
    sign_up(password_confirmation: "nope")
    assert_response :unprocessable_entity
    sign_up
    assert_redirected_to new_club_path(questions: PACK.slug)
    follow_redirect!
    assert_redirected_to edit_identity_email_path

    get verify_link
    follow_redirect! while response.redirect?
    assert_equal new_club_path(questions: PACK.slug), request.fullpath
    assert_select "[data-notice]", text: /#{PACK.title}/
    assert_select "form input[type=hidden][name=questions][value=?]", PACK.slug

    # A refused form keeps the pack too.
    post clubs_path, params: { questions: PACK.slug, club: { title: "", timezone: "UTC" } }
    assert_response :unprocessable_entity
    assert_select "form input[type=hidden][name=questions][value=?]", PACK.slug

    post clubs_path, params: { questions: PACK.slug, club: { title: "Nana's Stories", timezone: "UTC", default_number_questions: 3 } }
    prompts = Club.last.issues.flat_map { |issue| issue.questions.pluck(:prompt) }
    assert_equal 6, prompts.uniq.size
    assert_empty prompts - PACK.prompts
  end

  test "the verify link keeps the pack in another browser" do
    get sign_up_path(questions: PACK.slug)
    sign_up
    link = verify_link

    reset!
    get link
    follow_redirect! while response.redirect?
    assert_equal sign_in_path, request.path
    post sign_in_path, params: { email: "dana@example.com", password: "secret123" }
    assert_redirected_to new_club_path(questions: PACK.slug)
  end

  test "a verify link sent again keeps the pack" do
    sign_in_as create_user(email: "dana@example.com", verified: false)
    get new_club_path(questions: PACK.slug)
    post identity_email_verification_path
    assert_match "questions=#{PACK.slug}", verify_link
  end

  test "someone with an account signs in instead and keeps the pack" do
    get sign_up_path(questions: PACK.slug)
    post sign_in_path, params: { email: "alice@example.com", password: "password123" }
    assert_redirected_to new_club_path(questions: PACK.slug)
  end

  test "an unknown pack is ignored everywhere" do
    get sign_up_path(questions: "nope")
    sign_up
    assert_redirected_to edit_identity_email_path
    assert_no_match "questions=", verify_link

    user = User.find_by!(email: "dana@example.com")
    get identity_email_verification_path(sid: user.generate_token_for(:email_verification), questions: "nope")
    assert_redirected_to new_club_path
    get new_club_path(questions: "nope")
    assert_response :success
    assert_select "[data-notice]", count: 0
    assert_select "input[name=questions]", count: 0
    assert_difference "Club.count", 1 do
      post clubs_path, params: { questions: "nope", club: { title: "Plain", timezone: "UTC" } }
    end
    assert_empty Club.last.issues.flat_map { |issue| issue.questions.pluck(:prompt) } - Question.pluck(:prompt)
  end

  private

  def sign_up(**changes)
    post sign_up_path, params: { name: "Dana", email: "dana@example.com", password: "secret123",
                                 password_confirmation: "secret123", timezone: "UTC", **changes }
  end

  # The path in the newest verification email.
  def verify_link
    perform_enqueued_jobs
    html = Nokogiri::HTML(ActionMailer::Base.deliveries.last.html_part.body.to_s)
    URI(html.at_css("a[href*='/identity/email_verification?']")["href"]).request_uri
  end
end
