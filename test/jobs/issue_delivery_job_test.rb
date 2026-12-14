require "test_helper"

class IssueDeliveryJobTest < ActiveJob::TestCase
  setup do
    @club = create_club(owner: users(:alice))
    add_member(@club, users(:bob))
    add_member(@club, users(:carol), active: false)
    @issue = current_issue_for(@club)
  end

  test "creating an issue schedules delivery at deliver_at" do
    assert_enqueued_with(job: IssueDeliveryJob, args: [ @issue.id ], at: @issue.deliver_at)
  end

  test "delivers the issue to active members and generates the next issue" do
    create_answer(@club.membership(users(:bob)), question_for(@issue))
    assert_enqueued_emails 2 do
      assert_difference "@club.issues.count", 1 do
        IssueDeliveryJob.perform_now(@issue.id)
      end
    end
    assert @issue.reload.sent?
    assert_equal 2, @club.issues.unsent.count
  end

  test "delivered emails render" do
    create_answer(@club.membership(users(:bob)), question_for(@issue))
    perform_enqueued_jobs(only: [ NotificationJob, MailDeliveryJob ]) do
      IssueDeliveryJob.perform_now(@issue.id)
    end
    assert_equal %w[alice@example.com bob@example.com], ActionMailer::Base.deliveries.flat_map(&:to).sort
  end

  test "a newsletter that fails partway stays unsent so the job can run again" do
    create_answer(@club.membership(users(:bob)), question_for(@issue))
    stub_method(IssueMailer, :deliver_issue, ->(*) { raise "mail queue down" }) do
      assert_raises(RuntimeError) { IssueDeliveryJob.perform_now(@issue.id) }
    end
    assert_not @issue.reload.sent?, "mark the issue sent only after its emails are queued"
  end

  test "is a no-op for an already sent issue" do
    @issue.update_column(:sent_at, 1.hour.ago)
    assert_no_enqueued_emails do
      IssueDeliveryJob.perform_now(@issue.id)
    end
  end

  test "is a no-op for a missing issue" do
    assert_nothing_raised { IssueDeliveryJob.perform_now(0) }
  end

  test "is a no-op for an inactive club" do
    @club.update_column(:active, false)
    assert_no_enqueued_emails do
      IssueDeliveryJob.perform_now(@issue.id)
    end
    assert_not @issue.reload.sent?
  end
end
