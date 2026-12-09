require "test_helper"

class UserAdminTest < ActiveSupport::TestCase
  test "listed email with confirmed address is an admin, case and spacing ignored" do
    with_admin_emails("a@x.com, B@x.com") do
      user = create_user(email: "b@x.com", email_confirmed_at: Time.current)
      assert user.admin_email?
      assert user.admin?
    end
  end

  test "listed email without confirmation is not an admin" do
    with_admin_emails("b@x.com") do
      user = create_user(email: "b@x.com")
      assert user.admin_email?
      assert_not user.admin?
    end
  end

  test "empty or missing ADMIN_EMAILS means nobody is an admin" do
    user = create_user(email: "b@x.com", email_confirmed_at: Time.current)
    with_admin_emails("") { assert_not user.admin? }
    with_admin_emails(nil) { assert_not user.admin? }
  end

  test "changing email clears confirmation and admin access" do
    with_admin_emails("b@x.com,c@x.com") do
      user = create_user(email: "b@x.com", email_confirmed_at: Time.current)
      user.update!(email: "c@x.com")
      assert_nil user.email_confirmed_at
      assert_not user.admin?
    end
  end

  test "an explicit username survives later saves" do
    user = create_user(email: "zz@x.com")
    user.update!(username: "custom")
    user.update!(name: "Renamed")
    assert_equal "custom", user.reload.username
  end
end
