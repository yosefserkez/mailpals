require "test_helper"

# "Sit this one out", from an email link (no sign-in) and signed in.
class IssueSkipsTest < ActionDispatch::IntegrationTest
  setup do
    @club = create_club(owner: users(:alice), title: "Book Club")
    @bob = add_member(@club, users(:bob))
    @issue = current_issue_for(@club)
    @question = question_for(@issue)
    @token = AnswerLink.token_for(@bob, @issue)
  end

  test "the email link asks first, and opening it changes nothing" do
    assert_no_difference("IssueSkip.count") { get skip_link_path(token: @token) }
    assert_response :success
    assert_equal "noindex", response.headers["X-Robots-Tag"]
    assert_select "[data-message-page] form[method=post][action=?]", skip_link_path(token: @token), count: 1 do
      assert_select "button", text: "Sit this one out"
    end
  end

  test "sits out with no sign-in, and undoes it" do
    post skip_link_path(token: @token)
    assert_redirected_to skip_link_path(token: @token)
    assert @issue.sat_out_by?(@bob)

    follow_redirect!
    assert_select "h1", text: "Done. You're sitting this one out."
    assert_match "The newsletter still comes to you.", response.body
    assert_select "form[action=?] input[name=_method][value=delete]", skip_link_path(token: @token)
    assert_select "button", text: "Changed my mind"

    delete skip_link_path(token: @token)
    assert_redirected_to answer_link_path(token: @token)
    assert_not @issue.sat_out_by?(@bob)
  end

  test "a dead or made-up link does nothing" do
    @issue.update_column(:sent_at, Time.current)
    [ @token, "nope" ].each do |token|
      get skip_link_path(token: token)
      assert_response :unprocessable_entity
      assert_no_difference("IssueSkip.count") { post skip_link_path(token: token) }
      assert_response :unprocessable_entity
      delete skip_link_path(token: token)
      assert_response :unprocessable_entity
    end
  end

  test "a member who already answered is told there's nothing left to do" do
    create_answer(@bob, @question)
    post skip_link_path(token: @token)
    follow_redirect!
    assert_select "h1", text: "You already answered this one"
    assert_select "button", text: "Sit this one out", count: 0
    assert_equal 0, IssueSkip.count
  end

  test "sits out signed in, and undoes it" do
    sign_in_as users(:bob)
    get club_issue_skip_path(@club, @issue)
    assert_response :success
    assert_not @issue.sat_out_by?(@bob)

    post club_issue_skip_path(@club, @issue)
    assert_redirected_to club_issue_skip_path(@club, @issue)
    assert @issue.sat_out_by?(@bob)

    delete club_issue_skip_path(@club, @issue)
    assert_redirected_to club_issue_new_reply_path(@club, @issue)
    assert_not @issue.sat_out_by?(@bob)
  end

  test "outsiders, invitees and signed-out visitors can't" do
    add_member(@club, users(:carol), active: false)
    post club_issue_skip_path(@club, @issue)
    assert_redirected_to sign_in_path

    [ users(:carol), create_user ].each do |user|
      sign_in_as user
      post club_issue_skip_path(@club, @issue)
      assert_response :redirect
      assert_equal "You can't do that here. Ask the club owner if you need access.", flash[:alert]
    end
    assert_equal 0, IssueSkip.count
  end

  test "a sent issue can't be sat out" do
    @issue.update_column(:sent_at, Time.current)
    sign_in_as users(:bob)
    post club_issue_skip_path(@club, @issue)
    assert_redirected_to club_issue_path(@club, @issue)
    assert_equal 0, IssueSkip.count
  end

  test "the answer form offers it, signed in and from the email" do
    get answer_link_path(token: @token)
    assert_select "form[action=?] button", skip_link_path(token: @token), text: "Sit this one out"
    sign_in_as users(:bob)
    get club_issue_new_reply_path(@club, @issue)
    assert_select "form[action=?] button", club_issue_skip_path(@club, @issue), text: "Sit this one out"
    assert_select "form form", count: 0

    IssueSkip.sit_out!(@bob, @issue)
    get club_issue_new_reply_path(@club, @issue)
    assert_select "[data-sat-out] button", text: "Changed my mind"
    assert_select "button", text: "Sit this one out", count: 0

    create_answer(@bob, @question)
    get club_issue_new_reply_path(@club, @issue)
    assert_select "[data-sat-out], [data-sit-out]", count: 0
  end

  test "saving the form blank keeps sitting out, and one real answer ends it" do
    IssueSkip.sit_out!(@bob, @issue)
    post answer_link_path(token: @token), params: { answers: { @question.id => { content: "" } } }
    assert @issue.sat_out_by?(@bob)

    post answer_link_path(token: @token), params: { answers: { @question.id => { content: "Hi all" } } }
    assert_not @issue.sat_out_by?(@bob)
  end

  test "an answer from Up next ends it" do
    IssueSkip.sit_out!(@bob, @issue)
    sign_in_as users(:bob)
    post up_next_path, params: { question_id: @question.id, answers: { @question.id => { content: "Hi all" } } }
    assert_not @issue.sat_out_by?(@bob)
  end

  test "home and the club page stop asking, and lead back" do
    IssueSkip.sit_out!(@bob, @issue)
    sign_in_as users(:bob)
    get clubs_path
    assert_select "[data-deck-card]", count: 0
    assert_select "[data-answered]", count: 0
    assert_select "[data-club-line] a[href=?]", club_issue_skip_path(@club, @issue), text: "Sitting out"
    assert_select "#app-badge[data-app-badge-count-value='0']"

    get club_issues_path(@club)
    assert_select "a.button", text: "Answer now", count: 0
    assert_select "a[href=?]", club_issue_skip_path(@club, @issue)
  end

  test "nobody else sees who sat out, the owner included" do
    pages = [ clubs_path, club_issues_path(@club), club_issue_path(@club, @issue), club_members_path(@club), edit_club_issue_path(@club, @issue) ]
    sign_in_as users(:alice)
    get clubs_path # takes the "Signed in." toast
    before = pages.map { |path| get path; css_select("main, body").first.text.squish }
    IssueSkip.sit_out!(@bob, @issue)
    after = pages.map { |path| get path; css_select("main, body").first.text.squish }

    assert_equal before, after
    after.each { |text| assert_no_match(/sitting|sat out/i, text) }
    assert_equal 0, AnalyticsEvent.where(member_id: @bob.id).count
  end
end
