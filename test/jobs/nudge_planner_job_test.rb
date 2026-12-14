require "test_helper"

class NudgePlannerJobTest < ActiveJob::TestCase
  setup do
    travel_to ActiveSupport::TimeZone["Eastern Time (US & Canada)"].parse("2026-12-14 12:20")
    club = create_club(owner: users(:alice), title: "Book Club")
    add_member(club, users(:bob))
    add_member(club, users(:carol))
    current_issue_for(club).update_columns(open_at: 2.days.ago, deliver_at: 4.days.from_now)
    subscribe_device(users(:bob))
  end

  test "plans for every member with a device, and only them" do
    with_web_push { NudgePlannerJob.perform_now }
    assert_equal [ users(:bob).id ], Nudge.pluck(:user_id)
  end

  test "does nothing when push is off" do
    NudgePlannerJob.perform_now
    assert_equal 0, Nudge.count
  end

  test "one member's error doesn't stop the rest" do
    subscribe_device(users(:carol))
    calls = 0
    stub_method(NudgePlanner, :new, ->(user) { calls += 1; raise "boom" if user == users(:bob); NudgePlanner.allocate.tap { |p| p.send(:initialize, user) } }) do
      with_web_push { NudgePlannerJob.perform_now }
    end
    assert_equal 2, calls
    assert_equal [ users(:carol).id ], Nudge.pluck(:user_id)
  end
end
