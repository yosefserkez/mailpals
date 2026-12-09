require "test_helper"

# Each limited endpoint answers 429 once its counter is used up. Counters live in
# Rails.cache (a memory store in tests), which test_helper clears before each test.
class RateLimitsTest < ActionDispatch::IntegrationTest
  setup do
    @alice = users(:alice)
    @club = create_club(owner: @alice, title: "Alice's Club")
  end

  def assert_limited_after(allowed)
    allowed.times do
      yield
      assert_not_equal 429, response.status, "limited too early"
    end
    yield
    assert_response :too_many_requests
    assert_match "Too many requests", response.body
  end

  test "sign in" do
    assert_limited_after(10) { post sign_in_path, params: { email: "alice@example.com", password: "wrong" } }
  end

  test "sign up" do
    assert_limited_after(5) { post sign_up_path, params: { name: "X", email: "bad", password: "a" } }
  end

  test "password reset request" do
    assert_limited_after(5) { post identity_password_reset_path, params: { email: "nobody@example.com" } }
  end

  test "email verification resend" do
    sign_in_as @alice
    assert_limited_after(3) { post identity_email_verification_path }
  end

  test "email change" do
    sign_in_as @alice
    assert_limited_after(5) { patch identity_email_path, params: { email: "new@example.com", password_challenge: "wrong" } }
  end

  test "member invite" do
    sign_in_as @alice
    assert_limited_after(20) do
      post club_members_path(@club), params: { member: { display_name: "Pal", user_email: "pal#{SecureRandom.hex(3)}@example.com", role: "member" } }
    end
  end

  test "resend invitation" do
    member = add_member(@club, users(:carol), active: false)
    sign_in_as @alice
    assert_limited_after(10) { post resend_invitation_club_member_path(@club, member) }
  end

  test "comment create" do
    issue = current_issue_for(@club)
    answer = create_answer(@club.membership(@alice), question_for(issue))
    sign_in_as @alice
    assert_limited_after(30) { post club_issue_answer_comments_path(@club, issue, answer), params: { comment: { content: "Hi" } } }
  end

  test "issue deliver" do
    issue = current_issue_for(@club)
    sign_in_as @alice
    assert_limited_after(5) { post club_issue_deliver_path(@club, issue) }
  end

  test "limits on one action don't use up another action's counter" do
    member = add_member(@club, users(:carol), active: false)
    sign_in_as @alice
    10.times { post resend_invitation_club_member_path(@club, member) }
    post club_members_path(@club), params: { member: { display_name: "Eve", user_email: "eve@example.com", role: "member" } }
    assert_redirected_to club_members_url(@club)
  end
end
