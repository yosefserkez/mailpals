require "test_helper"

class Admin::GrowthTest < ActiveSupport::TestCase
  test "a club is active when two people wrote in an issue in the last 60 days" do
    lively = club_of(2)
    write_in(lively, lively.members, sent_at: 50.days.ago)
    one_writer = club_of(2)
    write_in(one_writer, one_writer.members.first(1), sent_at: 5.days.ago)
    old = club_of(2)
    write_in(old, old.members, sent_at: 70.days.ago)

    assert_equal 1, Admin::Growth.new.active_clubs
    assert_equal 1, Admin::Growth.new.active_clubs_weekly.last.last
  end

  test "a group letter counts as a letter, not a club, until it keeps going" do
    club = create_letter
    add_member(club)
    write_in(club, club.members, sent_at: 5.days.ago)
    assert_equal [ 0, 0, 1 ], [ Admin::Growth.new.active_clubs, Admin::Growth.new.new_clubs_weekly.sum(&:last), Admin::Growth.new.letters_sent ]

    assert club.keep_going!
    assert_equal [ 1, 1, 0 ], [ Admin::Growth.new.active_clubs, Admin::Growth.new.new_clubs_weekly.sum(&:last), Admin::Growth.new.letters_sent ]
  end

  test "blank answers don't make a club active" do
    club = club_of(2)
    write_in(club, club.members, sent_at: 5.days.ago, content: "")

    assert_equal 0, Admin::Growth.new.active_clubs
  end

  test "a new club counts once a second person joins" do
    create_club
    club_of(2)

    assert_equal 1, Admin::Growth.new.new_clubs_weekly.sum(&:last)
  end

  test "new clubs by source: a member who starts their own counts as that" do
    club = create_club(owner: create_user(signup_source: "google.com"))
    joiner = create_user(signup_source: "invitation")
    add_member(club, joiner)
    travel 1.day do
      add_member(create_club(owner: joiner, title: "Theirs"))
    end

    travel 2.days do
      assert_equal({ "a member of another club" => 1, "google.com" => 1 }, Admin::Growth.new.new_clubs_by_source)
    end
  end

  private

  def club_of(size)
    create_club.tap { |club| (size - 1).times { add_member(club) } }
  end

  def write_in(club, members, sent_at:, content: "Hello")
    issue = club.issues.first
    members.each { |member| create_answer(member, question_for(issue), content: content) }
    issue.update_columns(sent_at: sent_at)
  end
end
