require "test_helper"

class Broadcast::SegmentTest < ActiveSupport::TestCase
  test "club_managers returns owners and admins, not plain members or opted-out users" do
    owner = create_user
    club = create_club(owner: owner)
    club_admin = add_member(club, role: :admin).user
    plain = add_member(club).user
    opted_out_admin = add_member(club, role: :admin).user
    opted_out_admin.update!(marketing_opted_out_at: Time.current)

    users = Broadcast::Segment.users("club_managers")

    assert_includes users, owner
    assert_includes users, club_admin
    assert_not_includes users, plain
    assert_not_includes users, opted_out_admin
  end

  test "recently_active uses the days param" do
    recent = create_user
    stale = create_user
    recent.sessions.create!(created_at: 3.days.ago)
    stale.sessions.create!(created_at: 10.days.ago)

    users = Broadcast::Segment.users("recently_active", days: 7)

    assert_includes users, recent
    assert_not_includes users, stale
  end

  test "no_clubs returns users with no memberships" do
    loner = create_user
    member = create_club.members.first.user

    users = Broadcast::Segment.users("no_clubs")

    assert_includes users, loner
    assert_not_includes users, member
  end

  test "active_club_members returns active members of active clubs" do
    active_club = create_club
    paused_club = create_club
    paused_club.update!(active: false)
    in_active = add_member(active_club).user
    invited = add_member(active_club, active: false).user
    in_paused = add_member(paused_club).user

    users = Broadcast::Segment.users("active_club_members")

    assert_includes users, in_active
    assert_not_includes users, invited
    assert_not_includes users, in_paused
  end

  test "all excludes opted-out users" do
    user = create_user
    opted_out = create_user(marketing_opted_out_at: Time.current)

    users = Broadcast::Segment.users("all")

    assert_includes users, user
    assert_not_includes users, opted_out
  end
end
