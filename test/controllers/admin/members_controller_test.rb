require "test_helper"

class Admin::MembersControllerTest < ActionDispatch::IntegrationTest
  admin_emails "admin@example.com"

  setup do
    @admin = create_admin
    @club = create_club
    sign_in_as @admin
  end

  test "demoting the only owner fails with the validation message" do
    owner = @club.owner

    assert_no_difference -> { AdminAction.count } do
      patch admin_member_path(owner), params: { member: { role: "member" } }
    end
    assert_redirected_to admin_club_path(@club)
    assert_match "The club needs at least one owner", flash[:alert]
    assert_equal "owner", owner.reload.role
  end

  test "changing a role writes an audit row" do
    member = add_member(@club)

    assert_difference -> { AdminAction.where(action: "member.update").count }, 1 do
      patch admin_member_path(member), params: { member: { role: "admin" } }
    end
    assert_redirected_to admin_club_path(@club)
    assert_equal "admin", member.reload.role
  end

  test "removing a member deletes it and writes an audit row" do
    member = add_member(@club)

    assert_difference -> { AdminAction.where(action: "member.delete").count }, 1 do
      delete admin_member_path(member)
    end
    assert_redirected_to admin_club_path(@club)
    assert_not Member.exists?(member.id)
  end

  test "removing the only owner is refused" do
    owner = @club.owner

    assert_no_difference -> { Member.count } do
      delete admin_member_path(owner)
    end
    assert_redirected_to admin_club_path(@club)
    assert_match "only owner", flash[:alert]
  end
end
