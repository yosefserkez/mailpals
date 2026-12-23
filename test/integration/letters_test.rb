require "test_helper"

class LettersTest < ActionDispatch::IntegrationTest
  setup { @alice = users(:alice) }

  test "a visitor signs up first and comes back to the form" do
    get new_letter_path
    assert_redirected_to sign_up_path
    assert_equal new_letter_path, session[:redirect_path]
  end

  test "starting a letter leads to inviting people" do
    sign_in_as @alice
    get new_letter_path
    assert_response :success
    assert_select "h1", "Write a group letter"
    assert_select "option", text: "Birthday"

    assert_difference "Club.count", 1 do
      post letters_path, params: { group_letter: letter_params }
    end
    club = Club.last
    assert_redirected_to club_members_path(club, invite: 1, anchor: "invite")
    assert club.one_off?
    assert_equal "ruth@example.org", club.honoree_email
  end

  test "a bad form comes back with its errors and makes nothing" do
    sign_in_as @alice
    assert_no_difference "Club.count" do
      post letters_path, params: { group_letter: letter_params(honoree_email: @alice.email) }
    end
    assert_response :unprocessable_entity
    assert_select ".field-error"
  end

  test "same guards as a new club" do
    sign_in_as @alice
    assert_no_difference "Club.count" do
      post letters_path, params: { group_letter: letter_params, favorite_color: "red" }
    end
    3.times { create_letter(owner: @alice) }
    get new_letter_path
    assert_select "[data-club-limit]"
    assert_no_difference("Club.count") { post letters_path, params: { group_letter: letter_params } }
    assert_response :unprocessable_entity

    sign_in_as create_user(email: "new@example.com").tap { it.update_column(:verified, false) }
    get new_letter_path
    assert_redirected_to edit_identity_email_path
  end

  test "home offers a letter, and shows it before and after it goes out" do
    sign_in_as @alice
    get clubs_path
    assert_select "a[href=?]", new_letter_path, text: "Write a group letter"

    club = written_letter
    get clubs_path
    assert_select "[data-club-line]", text: /A letter for Ruth/
    club.issues.sole.deliver
    get clubs_path
    assert_select "[data-club-line]", text: /The letter went out/
  end

  test "settings hide the schedule and let the owner fix the address" do
    sign_in_as @alice
    club = create_letter(owner: @alice)
    get edit_club_path(club)
    assert_select "[name='club[honoree_email]']"
    %w[delivery_frequency delivery_time delivery_day timezone show_stats default_number_questions].each do |field|
      assert_select "[name='club[#{field}]']", false, field
    end

    patch club_path(club), params: { club: { honoree_email: "grandma@example.org", one_off: false, honoree_sent_at: 1.day.ago } }
    assert_equal "grandma@example.org", club.reload.honoree_email
    assert club.one_off?
    assert_nil club.honoree_sent_at

    patch club_path(club), params: { club: { honoree_email: @alice.email } }, as: :turbo_stream
    assert_response :unprocessable_entity
    assert_match "already in the group", response.body
  end

  test "a normal club's settings take no honoree" do
    sign_in_as @alice
    club = create_club(owner: @alice)
    get edit_club_path(club)
    assert_select "[name='club[honoree_email]']", false
    assert_select "[name='club[delivery_frequency]']"
    patch club_path(club), params: { club: { honoree_email: "x@example.org" } }
    assert_nil club.reload.honoree_email
  end

  test "the answer form and Up next say where the words go" do
    sign_in_as @alice
    club = create_letter(owner: @alice)
    get club_issue_new_reply_path(club, club.issues.sole)
    assert_select "[data-answer-header]", text: /goes to Ruth/
    get clubs_path
    assert_select "[data-deck-card]", text: /goes to Ruth/
  end

  test "the unsent letter can't be deleted on its own" do
    sign_in_as @alice
    club = create_letter(owner: @alice)
    get club_issue_path(club, club.issues.sole)
    assert_select "[data-next-issue]", text: /goes out/
    assert_no_difference("Issue.count") { delete club_issue_path(club, club.issues.sole) }
  end

  test "the owner keeps it going as a club" do
    club = written_letter
    issue = club.issues.sole
    issue.deliver

    sign_in_as users(:bob)
    get club_issue_path(club, issue)
    assert_select "[data-letter-afterword]", false
    post keep_going_club_path(club)
    assert club.reload.one_off?

    sign_in_as @alice
    get club_issue_path(club, issue)
    assert_select "[data-letter-afterword]", text: /on its way to Ruth/
    assert_select "form[action=?] button", keep_going_club_path(club), text: "Keep it going as a club"
    post keep_going_club_path(club)
    assert_redirected_to edit_club_path(club)
    assert_not club.reload.one_off?
    get club_issue_path(club, issue)
    assert_select "[data-letter-afterword]", false
  end

  test "it can't be kept going before it goes out" do
    sign_in_as @alice
    club = create_letter(owner: @alice)
    post keep_going_club_path(club)
    assert club.reload.one_off?
    assert_redirected_to club_path(club)
  end

  test "the honoree can't join from the invite link, and it doesn't say why" do
    club = create_letter(owner: @alice)
    sign_in_as create_user(name: "Ruth", email: "ruth@example.org")
    assert_no_difference("Member.count") { post join_by_code_path(club.invite_code) }
    assert_equal "You can't join this one. Ask whoever sent you the link.", flash[:alert]
  end

  test "the public page" do
    get "/group-letter"
    assert_response :success
    assert_select "h1", count: 1
    assert_select "a.button[href=?]", new_letter_path, count: 1
    get root_path
    assert_select "a[href=?]", group_letter_path
  end

  private

  def letter_params(**attrs)
    { honoree_name: "Ruth", honoree_email: "ruth@example.org", occasion: "birthday", goes_out_on: 10.days.from_now.to_date.iso8601, **attrs }
  end

  def written_letter
    club = create_letter(owner: @alice)
    bob = add_member(club, users(:bob))
    question = question_for(club.issues.sole)
    create_answer(club.membership(@alice), question)
    create_answer(bob, question)
    club
  end
end
