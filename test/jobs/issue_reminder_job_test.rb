require "test_helper"

class IssueReminderJobTest < ActiveJob::TestCase
  setup do
    @club = create_club(owner: users(:alice))
    @bob_member = add_member(@club, users(:bob))
    @issue = current_issue_for(@club)
  end

  test "reminds active members who have not answered" do
    create_answer(@bob_member, question_for(@issue))
    assert_enqueued_email_with IssueMailer, :reply_reminder, args: [ @club.membership(users(:alice)), @issue, { final: true } ] do
      IssueReminderJob.perform_now(@issue.id, 1.day)
    end
    assert_enqueued_emails 1
  end

  test "does nothing when the issue is not in progress" do
    @issue.update_column(:sent_at, Time.current)
    assert_no_enqueued_emails do
      IssueReminderJob.perform_now(@issue.id, 1.day)
    end
  end

  test "is a no-op for a missing issue" do
    assert_nothing_raised { IssueReminderJob.perform_now(0, 1.day) }
  end

  test "is a no-op for an inactive club" do
    @club.update_column(:active, false)
    assert_no_enqueued_emails do
      IssueReminderJob.perform_now(@issue.id, 1.day)
    end
  end
end
