require "test_helper"

class AdminActionTest < ActiveSupport::TestCase
  test "record! stores admin, action, target and a label that survives target deletion" do
    admin = create_admin
    user = create_user(email: "gone@example.com")
    action = AdminAction.record!(admin: admin, action: "user.delete", target: user, details: { reason: "spam" })

    assert_equal admin.id, action.admin_user_id
    assert_equal "user.delete", action.action
    assert_equal "spam", action.details["reason"]

    user.destroy!
    assert_equal "gone@example.com", action.reload.target_label
  end
end
