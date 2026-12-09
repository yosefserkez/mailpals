require "test_helper"

class Admin::MetricsTest < ActiveSupport::TestCase
  test "totals count all rows and recent deltas by created_at" do
    User.update_all(created_at: 60.days.ago)
    baseline = User.count
    3.times { create_user }
    create_user(created_at: 40.days.ago)

    users = Admin::Metrics.new.totals[:users]
    assert_equal baseline + 4, users[:total]
    assert_equal 3, users[:last_30]
    assert_equal 3, users[:last_7]
  end

  test "daily series is zero-filled for the whole window" do
    User.update_all(created_at: 60.days.ago)
    create_user(created_at: 2.days.ago)
    points = Admin::Metrics.new(window: 30).daily(User)

    assert_equal 30, points.size
    assert_equal Date.current, points.last.first
    assert_equal 1, points.sum(&:last)
    assert_equal 1, points.find { |day, _| day == 2.days.ago.to_date }.last
  end

  test "issues sent series counts by sent_at, not created_at" do
    club = create_club
    issue = club.issues.first
    issue.update_columns(sent_at: 3.days.ago, created_at: 20.days.ago)

    points = Admin::Metrics.new.series["Issues sent"]
    assert_equal 1, points.find { |day, _| day == 3.days.ago.to_date }.last
  end

  test "an unsupported window falls back to 30 days" do
    assert_equal 30, Admin::Metrics.new(window: "7").window
    assert_equal 90, Admin::Metrics.new(window: "90").window
  end
end
