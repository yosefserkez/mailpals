require "test_helper"

class ClubsHelperTest < ActionView::TestCase
  test "going_out says when, like a friend would" do
    Time.use_zone("Eastern Time (US & Canada)") do
      travel_to Time.zone.local(2026, 12, 14, 10, 0) do
        assert_equal "today at 6 pm", going_out(Time.zone.local(2026, 12, 14, 18, 0))
        assert_equal "tomorrow at 9:30 am", going_out(Time.zone.local(2026, 12, 15, 9, 30))
        assert_equal "Friday", going_out(Time.zone.local(2026, 12, 18, 18, 0))
        assert_equal "Dec 28", going_out(Time.zone.local(2026, 12, 28, 18, 0))
        assert_equal "Jan 4, 2027", going_out(Time.zone.local(2027, 1, 4, 18, 0))
        assert_equal "today", going_out(Time.zone.local(2026, 12, 14, 18, 0), clock: false)
      end
    end
  end

  test "going_out reads in the member's zone" do
    travel_to Time.utc(2026, 12, 15, 2, 0) do # Dec 14, 9 pm in New York
      Time.use_zone("Eastern Time (US & Canada)") do
        assert_equal "today at 11 pm", going_out(Time.utc(2026, 12, 15, 4, 0))
      end
    end
  end

  test "went_out says when it landed" do
    Time.use_zone("Eastern Time (US & Canada)") do
      travel_to Time.zone.local(2026, 12, 14, 10, 0) do
        assert_equal "today", went_out(Time.zone.local(2026, 12, 14, 8, 0))
        assert_equal "yesterday", went_out(Time.zone.local(2026, 12, 13, 18, 0))
        assert_equal "Wednesday", went_out(Time.zone.local(2026, 12, 9, 18, 0))
        assert_equal "Dec 1", went_out(Time.zone.local(2026, 12, 1, 18, 0))
        assert_equal "Dec 1, 2025", went_out(Time.zone.local(2025, 12, 1, 18, 0))
      end
    end
  end

  test "first_names keeps it short" do
    assert_equal "Ann", first_names(%w[Ann])
    assert_equal "Ann and Ben", first_names(%w[Ann Ben])
    assert_equal "Ann, Ben and Cat", first_names(%w[Ann Ben Cat])
    assert_equal "Ann, Ben and 3 others", first_names(%w[Ann Ben Cat Dan Eve])
  end
end
