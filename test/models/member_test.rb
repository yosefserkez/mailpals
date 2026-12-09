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

  test "a club can have at most 25 pending members" do
    InviteLimits::MAX_PENDING_PER_CLUB.times { |i| add_member(@club, create_user(email: "pending#{i}@example.com"), active: false) }
    member = @club.members.build(user: users(:bob))
    assert_not member.valid?
    assert_match "invitations that are not accepted yet", member.errors[:base].first

    # Joining active (by invite link) isn't capped.
    assert add_member(@club, users(:bob)).persisted?
  end

  test "a new account can invite 10 people per 24 hours" do
    inviter = create_user(email: "fresh@example.com")
    club = create_club(owner: inviter)
    10.times { |i| club.members.create!(user: create_user(email: "f#{i}@example.com"), invited_by: inviter) }

    member = club.members.build(user: users(:bob), invited_by: inviter)
    assert_not member.valid?
    assert_includes member.errors[:base], "You can send 10 invitations per 24 hours. Try again later."

    travel 25.hours do
      assert member.valid?
    end
  end

  test "an established account can invite 50 people per 24 hours" do
    inviter = users(:alice)
    inviter.update_column(:created_at, 30.days.ago)
    assert_equal 50, InviteLimits.max_per_inviter(inviter)
    clubs = 3.times.map { |i| create_club(owner: inviter, title: "Club #{i}") }
    50.times { |i| clubs[i % 3].members.create!(user: create_user(email: "e#{i}@example.com"), invited_by: inviter) }

    member = @club.members.build(user: users(:bob), invited_by: inviter)
    assert_not member.valid?
    assert_includes member.errors[:base], "You can send 50 invitations per 24 hours. Try again later."
  end

  test "an unverified user can't invite" do
    inviter = users(:alice)
    inviter.update_column(:verified, false)
    member = @club.members.build(user: users(:bob), invited_by: inviter.reload)
    assert_not member.valid?
    assert_includes member.errors[:base], "Verify your email address before you invite people."
  end
end
