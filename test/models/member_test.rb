require "test_helper"

class MemberTest < ActiveSupport::TestCase
  setup do
    @club = create_club(owner: users(:alice))
    @owner = @club.membership(users(:alice))
  end

  test "defaults role and display name" do
    member = @club.members.create!(user: users(:bob))
    assert member.member?
    assert_equal "Bob Member", member.display_name
    assert_equal "Invited", member.status
  end

  test "a user can join a club only once" do
    duplicate = @club.members.build(user: users(:alice))
    assert_not duplicate.valid?
    assert_includes duplicate.errors[:user_id], "is already a member of this club"
  end

  test "the last owner can't be demoted" do
    assert_not @owner.update(role: :member)
    assert_includes @owner.errors[:role], "can't be changed. There must be at least one owner."
  end

  test "unsubscribe token round trip" do
    token = @owner.generate_token_for(:club_unsubscribe)
    assert_equal @owner, Member.find_by_token_for(:club_unsubscribe, token)
  end

  test "hidden members are not visible" do
    bob = add_member(@club, users(:bob))
    assert @owner.can_see?(bob)
    HiddenMember.create!(hider: @owner, hidden: bob)
    assert_not @owner.reload.can_see?(bob)
    assert_not HiddenMember.new(hider: @owner, hidden: @owner).valid?
  end

  test "display name rejects links and long text" do
    member = @club.members.build(user: users(:bob), display_name: "Bob at bob.com/win")
    assert_not member.valid?
    assert member.errors[:display_name].any?

    member.display_name = "b" * 51
    assert_not member.valid?
    assert member.errors.of_kind?(:display_name, :too_long)
  end
end
