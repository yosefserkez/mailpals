require "test_helper"

class LandingStatsIntegrationTest < ActionDispatch::IntegrationTest
  BIG = LandingStats.new(active_clubs: 42, newsletters_sent: 1234, answers_written: 9876)

  test "the front page shows the counts under the hero" do
    stub_method(LandingStats, :current, -> { BIG }) do
      get root_path
    end

    assert_response :success
    assert_select "[data-landing-stats]" do
      assert_select "li", text: /42\s+clubs going right now/
      assert_select "li", text: /1,234\s+newsletters sent/
      assert_select "li", text: /9,876\s+answers written/
    end
  end

  test "small counts don't show at all" do
    stub_method(LandingStats, :current, -> { LandingStats.new(active_clubs: 3, newsletters_sent: 4, answers_written: 5) }) do
      get root_path
    end

    assert_response :success
    assert_select "[data-landing-stats]", count: 0
  end

  test "the counts never name a club or a person" do
    club = create_club(title: "Secret Society")
    add_member(club, create_user(name: "Hidden Person", email: "hidden@example.com"))
    stub_method(LandingStats, :current, -> { BIG }) do
      get root_path
    end

    assert_no_match(/Secret Society|Hidden Person|hidden@example.com/, response.body)
  end
end
