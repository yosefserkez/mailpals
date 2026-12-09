require "test_helper"

class Admin::ImpersonationsControllerTest < ActionDispatch::IntegrationTest
  admin_emails "admin@example.com"

  setup do
    @admin = create_admin
    @target = create_user(email: "target@example.com")
  end

  test "admin impersonates a user: banner shows, audited" do
    sign_in_as @admin

    assert_difference -> { @target.sessions.count } do
      post admin_user_impersonation_path(@target)
    end

    assert_redirected_to root_path
    assert AdminAction.exists?(action: "user.impersonate.start", target: @target, admin_user_id: @admin.id)

    get clubs_path
    assert_response :success
    assert_select "#impersonation-banner", text: /You are signed in as target@example.com/
  end

  test "exit returns to the admin, destroys the target session, audited" do
    sign_in_as @admin
    admin_session = @admin.sessions.last
    post admin_user_impersonation_path(@target)
    target_session = @target.sessions.last

    delete impersonation_exit_path

    assert_redirected_to admin_user_path(@target)
    assert_not Session.exists?(target_session.id)
    assert Session.exists?(admin_session.id)
    assert AdminAction.exists?(action: "user.impersonate.stop", target: @target, admin_user_id: @admin.id)

    get admin_users_path
    assert_response :success
    get clubs_path
    assert_select "#impersonation-banner", count: 0
  end

  test "non-admin cannot impersonate" do
    sign_in_as create_user

    assert_no_difference -> { Session.count } do
      post admin_user_impersonation_path(@target)
    end
    assert_redirected_to root_path
  end

  test "exit with no stored admin session is a no-op redirect to root" do
    sign_in_as @target

    assert_no_difference -> { Session.count } do
      delete impersonation_exit_path
    end
    assert_redirected_to root_path
    assert_not AdminAction.exists?(action: "user.impersonate.stop")
  end

  test "exit signs out when the stored admin is no longer an admin" do
    sign_in_as @admin
    post admin_user_impersonation_path(@target)

    with_admin_emails("") do
      delete impersonation_exit_path
    end

    assert_redirected_to sign_in_path
    assert_equal 0, @target.sessions.count
    get admin_users_path
    assert_redirected_to sign_in_path
  end

  test "admin cannot impersonate themselves" do
    sign_in_as @admin

    assert_no_difference -> { Session.count } do
      post admin_user_impersonation_path(@admin)
    end
    assert_redirected_to admin_user_path(@admin)
    assert_not AdminAction.exists?(action: "user.impersonate.start")
  end

  test "sign-out during impersonation forgets it for the next user on the browser" do
    sign_in_as @admin
    post admin_user_impersonation_path(@target)
    delete session_path(@target.sessions.last)

    other = create_user
    sign_in_as other
    get clubs_path
    assert_select "#impersonation-banner", count: 0

    delete impersonation_exit_path
    assert_redirected_to root_path
    get admin_users_path
    assert_redirected_to root_path, "the admin session must not be restored"
  end
end
