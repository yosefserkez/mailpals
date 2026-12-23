require "test_helper"

# Until a second person joins, a club sends nothing but a newsletter with real answers in it.
class ClubOfOneTest < ActiveSupport::TestCase
  setup do
    @club = create_club(owner: users(:alice), delivery_frequency: 7)
    @issue = current_issue_for(@club)
  end

  test "no reminders until someone joins" do
    assert_no_enqueued_emails { @issue.send_reminder_emails(1.day) }

    add_member(@club, users(:bob))
    assert_enqueued_emails(2) { Issue.find(@issue.id).send_reminder_emails(1.day) }
  end

  test "an invitation nobody accepted isn't company" do
    add_member(@club, users(:bob), active: false)
    assert @club.alone?
  end

  test "an empty issue goes by without a crickets note" do
    assert_no_enqueued_emails { assert_equal :silent, @issue.deliver }
  end

  test "it still naps after three empty issues, with one email" do
    outcomes = nil
    assert_enqueued_emails(1) do
      outcomes = 3.times.map do
        issue = @club.reload.issues.unsent.order(:deliver_at).first
        travel_to issue.deliver_at
        issue.deliver
      end
    end
    assert_equal %i[silent silent paused], outcomes
  end

  test "the owner's own answer still goes out" do
    create_answer(@club.owner, question_for(@issue))
    assert_equal :newsletter, @issue.deliver
  end

  test "the Sunday note leaves it out" do
    assert_empty WeeklyNote.new(users(:alice)).this_week + WeeklyNote.new(users(:alice)).still_open
    add_member(@club, users(:bob))
    assert_not_empty WeeklyNote.new(users(:alice)).this_week + WeeklyNote.new(users(:alice)).still_open
  end

  test "no nudges for it" do
    @issue.update_columns(open_at: 3.days.ago)
    assert_empty NudgePlanner.new(users(:alice)).candidates
    add_member(@club, users(:bob))
    assert_not_empty NudgePlanner.new(users(:alice)).candidates
  end
end
