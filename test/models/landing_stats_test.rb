require "test_helper"

class LandingStatsTest < ActiveSupport::TestCase
  # A club that counts: active, two active members, and a newsletter with a real
  # answer that went out within the window.
  def lively_club(sent_at: 1.week.ago, members: 2, content: "We got a dog")
    club = create_club
    (members - 1).times { add_member(club) }
    issue = current_issue_for(club)
    create_answer(club.members.first, question_for(issue), content: content)
    issue.update_columns(sent_at: sent_at)
    club
  end

  test "counts a lively club" do
    lively_club
    assert_equal 1, LandingStats.compute.active_clubs
  end

  test "skips a paused club" do
    lively_club.update!(active: false)
    assert_equal 0, LandingStats.compute.active_clubs
  end

  test "skips a club with one member" do
    lively_club(members: 1)
    assert_equal 0, LandingStats.compute.active_clubs
  end

  test "pending invites do not count as members" do
    club = lively_club(members: 1)
    add_member(club, active: false)
    assert_equal 0, LandingStats.compute.active_clubs
  end

  test "skips a club whose last newsletter is older than the window" do
    lively_club(sent_at: (LandingStats::ACTIVE_WINDOW + 1.day).ago)
    assert_equal 0, LandingStats.compute.active_clubs
  end

  test "skips a club whose recent issues had no real answers" do
    lively_club(content: "  ")
    assert_equal 0, LandingStats.compute.active_clubs
  end

  test "skips a club whose answered issue has not gone out yet" do
    club = create_club
    add_member(club)
    create_answer(club.members.first, question_for(current_issue_for(club)))
    assert_equal 0, LandingStats.compute.active_clubs
  end

  test "a group letter counts as a newsletter, but isn't a club that's going" do
    club = lively_club
    club.update_columns(one_off: true, honoree_name: "Ruth")
    stats = LandingStats.compute
    assert_equal [ 0, 1, 1 ], [ stats.active_clubs, stats.newsletters_sent, stats.answers_written ]
  end

  test "counts a club once with many answers and issues" do
    club = lively_club
    create_answer(club.members.second, question_for(club.issues.where.not(sent_at: nil).first))
    assert_equal 1, LandingStats.compute.active_clubs
  end

  test "counts newsletters sent and answers written, all time, real answers only" do
    lively_club(sent_at: 1.year.ago)
    lively_club
    lively_club(content: "")

    stats = LandingStats.compute
    assert_equal 2, stats.newsletters_sent
    assert_equal 2, stats.answers_written
  end

  test "current caches the counts" do
    assert_equal 0, LandingStats.current.active_clubs
    lively_club
    assert_equal 0, LandingStats.current.active_clubs

    Rails.cache.clear
    assert_equal 1, LandingStats.current.active_clubs
  end

  test "shows only stats above their floor" do
    stats = LandingStats.new(active_clubs: 9, newsletters_sent: 500, answers_written: 3000)
    assert_equal %i[newsletters_sent answers_written], stats.visible.keys

    assert_empty LandingStats.new(active_clubs: 1, newsletters_sent: 2, answers_written: 3).visible
  end
end
