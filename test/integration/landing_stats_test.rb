require "test_helper"

class LandingStatsIntegrationTest < ActionDispatch::IntegrationTest
  BIG = LandingStats.new(active_clubs: 42, newsletters_sent: 1234, answers_written: 9876)

  test "landing page shows the stats in a refreshing frame" do
    stub_method(LandingStats, :current, -> { BIG }) do
      get root_path
    end

    assert_response :success
    assert_select "turbo-frame#landing_stats[data-controller=refresh-frame][data-refresh-frame-url-value=?]", landing_stats_path do
      assert_select "li", text: /42\s+clubs going right now/
      assert_select "li", text: /1,234\s+newsletters sent/
      assert_select "li", text: /9,876\s+answers written/
    end
  end

  test "landing page hides the stats when every count is small" do
    stub_method(LandingStats, :current, -> { LandingStats.new(active_clubs: 3, newsletters_sent: 4, answers_written: 5) }) do
      get root_path
    end

    assert_response :success
    assert_select "turbo-frame#landing_stats", count: 1
    assert_select "turbo-frame#landing_stats li", count: 0
  end

  test "stats endpoint returns only the frame, without sign in" do
    stub_method(LandingStats, :current, -> { BIG }) do
      get landing_stats_path
    end

    assert_response :success
    assert_no_match(/<html/, response.body)
    assert_select "turbo-frame#landing_stats li", count: 3
  end

  test "stats endpoint shows nothing identifying" do
    club = create_club(title: "Secret Society")
    add_member(club, create_user(name: "Hidden Person", email: "hidden@example.com"))

    get landing_stats_path

    assert_response :success
    assert_no_match(/Secret Society|Hidden Person|hidden@example.com/, response.body)
  end
end
