require "test_helper"

class WeeklyNoteTest < ActiveSupport::TestCase
  # Sunday, December 13, 2026, 18:10 in New York.
  SUNDAY_EVENING = Time.find_zone("Eastern Time (US & Canada)").local(2026, 12, 13, 18, 10)

  setup do
    travel_to SUNDAY_EVENING
    @pat = create_user(name: "Pat")
    @book = create_club(owner: create_user, title: "Book Club")
    @pat_book = add_member(@book, @pat)
    @book_issue = current_issue_for(@book)
    @book_issue.update_columns(deliver_at: 4.days.from_now)
  end

  teardown { travel_back }

  test "lists an issue going out this week with the questions left" do
    note = WeeklyNote.new(@pat)

    entry = note.this_week.sole
    assert_equal [ @pat_book, @book_issue ], [ entry.member, entry.issue ]
    assert_equal UpNext.new(@pat).left_in(@book_issue), entry.left
    assert_not entry.answered
    assert_not entry.opens_later
    assert note.worth_sending?
  end

  test "an answered issue shows as answered and isn't worth an email alone" do
    create_answer(@pat_book, question_for(@book_issue))

    note = WeeklyNote.new(@pat)
    assert note.this_week.sole.answered
    assert_not note.worth_sending?
  end

  test "an issue the member sits out isn't listed, and doesn't count as answered" do
    IssueSkip.sit_out!(@pat_book, @book_issue)

    note = WeeklyNote.new(@pat)
    assert_empty note.this_week
    assert_empty note.still_open
    assert_not note.worth_sending?
  end

  test "issues going out after this week are still open, unanswered only" do
    @book_issue.update_columns(deliver_at: 10.days.from_now)
    family = create_club(owner: create_user, title: "Family")
    pat_family = add_member(family, @pat)
    family_issue = current_issue_for(family)
    family_issue.update_columns(deliver_at: 12.days.from_now)
    create_answer(pat_family, question_for(family_issue))

    note = WeeklyNote.new(@pat)
    assert_empty note.this_week
    assert_equal [ @book_issue ], note.still_open.map(&:issue)
  end

  test "an issue that opens later this week says so" do
    @book_issue.update_columns(open_at: 2.days.from_now)

    entry = WeeklyNote.new(@pat).this_week.sole
    assert entry.opens_later
    assert_not WeeklyNote.new(@pat).worth_sending?
  end

  test "last week lists real newsletters only" do
    sent = @book.issues.create!(title: "Issue #0", open_at: 20.days.ago, deliver_at: 3.days.ago)
    create_answer(@pat_book, sent.questions.first || sent.issue_questions.first)
    sent.update_columns(sent_at: 3.days.ago)
    empty = @book.issues.create!(title: "Issue #-1", open_at: 30.days.ago, deliver_at: 2.days.ago)
    empty.update_columns(sent_at: 2.days.ago)
    old = @book.issues.create!(title: "Issue #-2", open_at: 40.days.ago, deliver_at: 9.days.ago)
    create_answer(@pat_book, old.issue_questions.first)
    old.update_columns(sent_at: 9.days.ago)

    assert_equal [ sent ], WeeklyNote.new(@pat).last_week.map(&:issue)
  end

  test "paused clubs and inactive memberships stay out" do
    @book.update_column(:active, false)
    other = create_club(owner: create_user, title: "Old Friends")
    add_member(other, @pat, active: false)

    note = WeeklyNote.new(@pat)
    assert_empty note.this_week
    assert_not note.worth_sending?
  end

  test "due on Sunday at 18:00 in the member's zone, once a week" do
    assert WeeklyNote.new(@pat).due?

    travel_to SUNDAY_EVENING - 1.hour
    assert_not WeeklyNote.new(@pat).due?, "17:10 is too early"

    travel_to SUNDAY_EVENING + 1.day
    assert_not WeeklyNote.new(@pat).due?, "Monday isn't Sunday"

    travel_to SUNDAY_EVENING
    @pat.update!(weekly_note_sent_at: 2.days.ago)
    assert_not WeeklyNote.new(@pat).due?, "already had one this week"
  end

  test "a user with no zone yet follows their club's zone" do
    @pat.update!(timezone: "UTC")
    @book.update!(timezone: "Pacific Time (US & Canada)")

    assert_not WeeklyNote.new(@pat.reload).due?, "15:10 in Los Angeles"
    travel_to SUNDAY_EVENING + 3.hours
    assert WeeklyNote.new(@pat.reload).due?
  end

  test "not due for a user who turned it off or has nothing to answer" do
    @pat.update!(weekly_note_opted_out_at: 1.week.ago)
    assert_not WeeklyNote.new(@pat).due?

    @pat.update!(weekly_note_opted_out_at: nil)
    create_answer(@pat_book, question_for(@book_issue))
    assert_not WeeklyNote.new(@pat).due?
  end
end
