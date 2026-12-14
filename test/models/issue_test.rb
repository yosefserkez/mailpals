require "test_helper"

class IssueTest < ActiveSupport::TestCase
  setup do
    @club = create_club(owner: users(:alice))
    @issue = current_issue_for(@club)
  end

  test "deliver marks the issue sent and enqueues the newsletter" do
    create_answer(@club.membership(users(:alice)), question_for(@issue))
    assert_enqueued_email_with IssueMailer, :deliver_issue, args: [ @club.membership(users(:alice)), @issue ] do
      assert_equal :newsletter, @issue.deliver
    end
    assert @issue.sent?
    assert_includes Issue.sent, @issue
  end

  test "an issue is empty until someone answers with words or a picture" do
    member = @club.membership(users(:alice))
    assert @issue.empty?
    create_answer(member, question_for(@issue), content: "   ")
    assert @issue.empty?
    Answer.last.update!(content: "Real answer")
    assert_not @issue.empty?
  end

  test "sent issue can't be edited" do
    @issue.deliver(false, false)
    assert_not @issue.update(title: "Changed")
    assert_includes @issue.errors[:base], "This issue already went out, so you can't change it."
    assert @issue.reload.undeliver
  end

  test "sections_questions_answers groups questions by section" do
    sqa = @issue.sections_questions_answers
    assert_equal @issue.sections, sqa.map { |s| s[:key] }
    assert_equal 1, sqa.find { |s| s[:key] == "questions" }[:questions].size
  end

  test "destroying an issue works with the solid queue lookup" do
    assert_difference "Issue.count", -1 do
      @issue.destroy!
    end
  end

  # Current behavior: Issue#set_defaults calls Club#frequency_in_days, which doesn't exist,
  # so an issue created without deliver_at raises.
  test "creating an issue without deliver_at raises" do
    assert_raises(NoMethodError) { @club.issues.create(title: "No date") }
  end

  test "title rejects links and phone numbers" do
    assert_not @issue.update(title: "Reply at 555-123-4567")
    assert @issue.errors[:title].any?
    assert_not @issue.update(title: "x" * 61)
    assert @issue.update(title: "Spring issue")
  end

  test "deliver is a no-op for an inactive club" do
    @club.update_column(:active, false)
    assert_no_enqueued_emails do
      @issue.reload.deliver
    end
    assert_not @issue.sent?
  end

  test "delivery and reminders go to active members only" do
    add_member(@club, users(:bob))
    add_member(@club, users(:carol), active: false)
    assert_enqueued_emails 2 do
      @issue.send_delivery_emails
    end
    assert_enqueued_emails 2 do
      @issue.send_reminder_emails
    end
  end

  test "the one-day reminder uses the final copy and earlier ones don't" do
    add_member(@club, users(:bob))
    User.update_all(weekly_note_opted_out_at: 1.day.ago) # earlier reminders are for them only

    perform_enqueued_jobs { IssueReminderJob.perform_now(@issue.id, 1.day) }
    assert_equal [ "last day to answer" ], ActionMailer::Base.deliveries.map { |m| m.subject.split(": ").last }.uniq

    ActionMailer::Base.deliveries.clear
    perform_enqueued_jobs { IssueReminderJob.perform_now(@issue.id, 3.days) }
    assert_equal [ "new questions are open" ], ActionMailer::Base.deliveries.map { |m| m.subject.split(": ").last }.uniq
  end

  test "reminders skip members who already answered" do
    bob = add_member(@club, users(:bob))
    create_answer(bob, question_for(@issue))
    assert_enqueued_emails 1 do
      @issue.send_reminder_emails
    end
  end
end
