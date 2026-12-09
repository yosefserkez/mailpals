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

  test "still reminds a member who saved the form blank" do
    create_answer(@bob_member, question_for(@issue), content: "  ")
    assert_enqueued_email_with IssueMailer, :reply_reminder, args: [ @bob_member, @issue, { final: true } ] do
      IssueReminderJob.perform_now(@issue.id, 1.day)
    end
  end

  test "nudges the phones of members who have not answered" do
    subscribe_device(users(:bob))
    subscribe_device(users(:alice))
    create_answer(@club.membership(users(:alice)), question_for(@issue))

    with_web_push do
      IssueReminderJob.perform_now(@issue.id, 1.day)
    end

    push_jobs = enqueued_jobs.select { |job| job[:job] == PushDeliveryJob }
    assert_equal 1, push_jobs.size
    assert_match "/issues/#{@issue.id}/reply", push_jobs.first[:args].last.dig("notification", "navigate")
  end
end
