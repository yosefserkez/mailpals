require "test_helper"

# Joining from an invite link without an account.
class JoinRequestsTest < ActionDispatch::IntegrationTest
  include ActionMailer::TestHelper

  setup do
    @club = create_club(owner: users(:alice), title: "Book Club")
  end

  test "a signed-out visitor sees the club and two fields" do
    get join_by_code_path(@club.invite_code)
    assert_response :success
    assert_select "h1", "Join Book Club"
    assert_select "form[action=?]", join_request_path(@club.invite_code) do
      assert_select "input[name=name]"
      assert_select "input[name=email]"
      assert_select "input[type=password]", count: 0
    end
  end

  test "name and email, one email, a password, and they're in" do
    get join_by_code_path(@club.invite_code)
    ask("gran@example.com", name: "Gran")
    assert_select "h1", "Check your email"
    member = @club.members.joins(:user).find_by!(users: { email: "gran@example.com" })
    assert_not member.active?
    assert_equal "invite link", member.user.signup_source

    perform_enqueued_jobs
    link = ActionMailer::Base.deliveries.last.html_part.body.to_s[/sid=([^"&]+)/, 1]
    get edit_identity_password_reset_path(sid: CGI.unescape(link))
    assert_response :success
    patch identity_password_reset_path, params: { sid: CGI.unescape(link), password: "password123", password_confirmation: "password123" }

    assert_redirected_to club_path(@club)
    assert member.reload.active?
    assert member.user.verified?
    get clubs_path
    assert_response :success
  end

  test "the page says the same for a member, a stranger and someone with an account" do
    pages = [ "alice@example.com", "bob@example.com", "stranger@example.com" ].map do |email|
      ask(email)
      assert_response :success
      css_select("[data-message-page]").text.sub(email, "")
    end
    assert_equal 1, pages.uniq.size
  end

  test "someone already in the club gets no email" do
    assert_no_enqueued_emails { ask(users(:alice).email) }
  end

  test "someone with an account signs in to accept, and isn't added before that" do
    assert_enqueued_emails(1) { ask(users(:bob).email) }
    assert_not @club.membership(users(:bob)).active?
  end

  test "asking again within the hour sends nothing more" do
    ask("gran@example.com")
    assert_no_enqueued_emails { ask("gran@example.com") }
    travel 2.hours
    assert_enqueued_emails(1) { ask("gran@example.com") }
  end

  test "a throwaway inbox, a missing name and a bad address are refused" do
    assert_no_difference [ "User.count", "Member.count" ] do
      ask("x@#{DisposableEmail.domains.first}")
      assert_response :unprocessable_entity
      ask("gran@example.com", name: " ")
      assert_response :unprocessable_entity
      ask("not an address")
      assert_response :unprocessable_entity
    end
  end

  test "a full club takes no more" do
    @club.update!(member_limit: 1)
    assert_no_difference("User.count") { ask("gran@example.com") }
    assert_response :unprocessable_entity
  end

  test "a post without the form's clock is refused" do
    assert_no_difference "User.count" do
      post join_request_path(@club.invite_code), params: { name: "Bot", email: "bot@example.com", FormGuard::STARTED => "" }
    end
  end

  test "signing in from the page comes back to it" do
    get join_by_code_path(@club.invite_code)
    post sign_in_path, params: { email: users(:bob).email, password: TEST_PASSWORD }
    assert_redirected_to join_by_code_path(@club.invite_code)
  end

  test "an emailed invitation signs them in but still waits for a yes" do
    MemberInvitation.create(club: @club, inviter: users(:alice), email: "gran@example.com", display_name: "Gran", role: "member")
    user = User.find_by!(email: "gran@example.com")
    patch identity_password_reset_path, params: { sid: user.generate_token_for(:invitation), password: "password123", password_confirmation: "password123" }

    assert_redirected_to clubs_path
    assert_not @club.membership(user).active?
    follow_redirect!
    assert_select "#pending-invites", text: /Book Club/
  end

  test "a plain password reset still doesn't sign anyone in" do
    patch identity_password_reset_path, params: { sid: users(:bob).generate_token_for(:password_reset), password: "newpassword1", password_confirmation: "newpassword1" }
    assert_redirected_to sign_in_path
  end

  private

  def ask(email, name: "Someone")
    post join_request_path(@club.invite_code), params: { name: name, email: email }
  end

  test "a group letter's page says who reads it" do
    club = create_letter(honoree_name: "Ruth")
    get join_by_code_path(invite_code: club.invite_code)
    assert_select "p", text: /goes to Ruth, and the group reads it too/
  end
end
