require "test_helper"

class SignupSourceFlowTest < ActionDispatch::IntegrationTest
  admin_emails "admin@example.com"

  test "sign-up saves where the visitor first came from" do
    get guide_path("letterloop-alternatives"), headers: { "Referer" => "https://www.google.com/" }
    get sign_up_path, headers: { "Referer" => "http://www.example.com/guides/letterloop-alternatives" }
    sign_up("new@example.com")

    user = User.find_by!(email: "new@example.com")
    assert_equal [ "google.com", "/guides/letterloop-alternatives" ], [ user.signup_source, user.signup_page ]
  end

  test "an invite link counts as one, without its code" do
    club = create_club
    get join_by_code_path(club.invite_code)
    sign_up("friend@example.com")

    user = User.find_by!(email: "friend@example.com")
    assert_equal [ "invite link", "/join" ], [ user.signup_source, user.signup_page ]
  end

  test "someone invited by email counts as an invitation" do
    club = create_club
    MemberInvitation.create(club: club, inviter: club.owner.user, email: "gran@example.com", display_name: "Gran", role: "member")

    assert_equal "invitation", User.find_by!(email: "gran@example.com").signup_source
  end

  test "the admin overview shows growth, and a user's page shows where they came from" do
    sign_in_as create_admin
    get admin_root_path
    assert_response :success
    assert_select "[data-growth] [data-active-clubs]"

    get admin_user_path(create_user(signup_source: "producthunt", signup_page: "/"))
    assert_select "dd", text: "producthunt · /"
  end

  private

  def sign_up(email)
    post sign_up_path, params: { name: "New", email: email, password: "password123", password_confirmation: "password123", timezone: "UTC" }
    assert_response :redirect
  end
end
