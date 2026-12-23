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

  test "skips a member who sits this one out" do
    IssueSkip.sit_out!(@bob_member, @issue)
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

  test "sends no nudges: the nudge planner paces those" do
    subscribe_device(users(:bob))
    with_web_push do
      IssueReminderJob.perform_now(@issue.id, 1.day)
    end
    assert_no_enqueued_jobs only: PushDeliveryJob
  end

  test "staggers a member's reminders for several clubs that land together" do
    other = create_club(owner: users(:carol), title: "Family")
    add_member(other, users(:bob))
    later = current_issue_for(other)
    later.update_columns(deliver_at: @issue.deliver_at + 1.minute)
    clear_enqueued_jobs

    IssueReminderJob.perform_now(@issue.id, 1.day)
    bob_mail = lambda do |issue|
      reminders = enqueued_jobs.select do |job|
        next false unless job[:job] == NotificationJob

        name, member, reminded, = ActiveJob::Arguments.deserialize(job[:args])
        name == "ReminderNotification" && member.user == users(:bob) && reminded == issue
      end
      reminders + enqueued_jobs.select do |job|
        next false unless job[:job] == IssueMailer.delivery_job

        mailer, action, _, options = ActiveJob::Arguments.deserialize(job[:args])
        mailer == "IssueMailer" && action == "reply_reminder" && options[:args].first.user == users(:bob) && options[:args].second == issue
      end
    end
    # The reminder that goes now runs at once and queues the email; the later one
    # waits in its NotificationJob.
    assert_nil bob_mail.call(@issue).sole[:at], "the sooner issue goes now"

    IssueReminderJob.perform_now(later.id, 1.day)
    at = bob_mail.call(later).sole[:at]
    assert_in_delta 3.hours.from_now.to_f, at, 5, "the later one waits 3 hours"
  end

  test "doesn't stagger reminders that are far apart" do
    other = create_club(owner: users(:carol), title: "Family")
    add_member(other, users(:bob))
    current_issue_for(other).update_columns(deliver_at: @issue.deliver_at - 10.hours)
    clear_enqueued_jobs

    IssueReminderJob.perform_now(@issue.id, 1.day)
    assert enqueued_jobs.select { |job| job[:job] == IssueMailer.delivery_job }.all? { |job| job[:at].nil? }
  end

  test "earlier reminders go only to members who turned the Sunday note off" do
    users(:alice).update!(weekly_note_opted_out_at: 1.day.ago)
    assert_enqueued_email_with IssueMailer, :reply_reminder, args: [ @club.membership(users(:alice)), @issue, { final: false } ] do
      IssueReminderJob.perform_now(@issue.id, 3.days)
    end
    assert_enqueued_emails 1
  end

  test "the last-day reminder skips a member whose Sunday note just went out" do
    users(:bob).update!(weekly_note_sent_at: 2.hours.ago)
    users(:alice).update!(weekly_note_sent_at: 13.hours.ago)
    assert_enqueued_email_with IssueMailer, :reply_reminder, args: [ @club.membership(users(:alice)), @issue, { final: true } ] do
      IssueReminderJob.perform_now(@issue.id, 1.day)
    end
    assert_enqueued_emails 1
  end
end
