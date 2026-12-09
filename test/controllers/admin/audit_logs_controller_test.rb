require "test_helper"

class Admin::AuditLogsControllerTest < ActionDispatch::IntegrationTest
  admin_emails "admin@example.com"

  test "lists and filters admin actions" do
    admin = create_admin
    AdminAction.record!(admin: admin, action: "user.delete", target: create_user(email: "x@example.com"))
    AdminAction.record!(admin: admin, action: "club.update", target: nil)

    sign_in_as admin
    get admin_audit_logs_path(action_name: "user.delete")
    assert_response :success
    assert_select "td", text: "user.delete"
    assert_select "td", text: "club.update", count: 0
  end

  test "non-admin cannot view the audit log" do
    sign_in_as create_user
    get admin_audit_logs_path
    assert_redirected_to root_path
  end
end
