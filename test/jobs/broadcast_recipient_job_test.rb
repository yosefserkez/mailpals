require "test_helper"

class BroadcastRecipientJobTest < ActiveJob::TestCase
  include ActionMailer::TestHelper

  # Delivery method that raises the configured error, standing in for Resend.
  class FailingDelivery
    cattr_accessor :error

    def initialize(_settings) = nil

    def deliver!(_mail)
      raise error
    end
  end
  ActionMailer::Base.add_delivery_method :failing, FailingDelivery

  setup do
    @user = create_user
    @broadcast = Broadcast.create!(subject: "News", body: "Hello", segment: "all", status: "sending",
                                   started_at: Time.current, recipients_built_at: Time.current)
    @recipient = @broadcast.recipients.create!(user: @user)
  end

  def with_failing_delivery(error)
    FailingDelivery.error = error
    previous = BroadcastMailer.delivery_method
    BroadcastMailer.delivery_method = :failing
    yield
  ensure
    BroadcastMailer.delivery_method = previous
  end

  test "a successful send marks the row sent and finalizes the broadcast" do
    assert_emails 1 do
      BroadcastRecipientJob.perform_now(@recipient.id)
    end

    assert_equal "sent", @recipient.reload.status
    assert_not_nil @recipient.sent_at
    @broadcast.reload
    assert_equal "sent", @broadcast.status
    assert_equal 1, @broadcast.sent_count
    assert_equal 0, @broadcast.failed_count
    assert_not_nil @broadcast.finished_at
  end

  test "the broadcast stays sending while other rows are pending" do
    @broadcast.recipients.create!(user: create_user)

    BroadcastRecipientJob.perform_now(@recipient.id)

    assert_equal "sending", @broadcast.reload.status
  end

  test "a row already sent sends nothing" do
    @recipient.update!(status: "sent")

    assert_no_emails { BroadcastRecipientJob.perform_now(@recipient.id) }
  end

  test "two runs for the same pending row send one email" do
    assert_emails 1 do
      BroadcastRecipientJob.perform_now(@recipient.id)
      BroadcastRecipientJob.perform_now(@recipient.id)
    end
  end

  test "a user who opted out after enqueue is skipped" do
    @user.update!(marketing_opted_out_at: Time.current)

    assert_no_emails { BroadcastRecipientJob.perform_now(@recipient.id) }
    assert_equal "skipped", @recipient.reload.status
  end

  test "a rate-limit error puts the row back to pending and retries" do
    with_failing_delivery(Resend::Error::RateLimitExceededError.new("Too many requests", 429)) do
      assert_enqueued_with(job: BroadcastRecipientJob, args: [ @recipient.id ]) do
        BroadcastRecipientJob.perform_now(@recipient.id)
      end
    end

    assert_equal "pending", @recipient.reload.status
    assert_equal "sending", @broadcast.reload.status
  end

  test "a rate-limit error on the last attempt marks the row failed" do
    with_failing_delivery(Resend::Error::RateLimitExceededError.new("Too many requests", 429)) do
      perform_enqueued_jobs { BroadcastRecipientJob.perform_later(@recipient.id) }
    end

    @recipient.reload
    assert_equal "failed", @recipient.status
    assert_equal "Too many requests", @recipient.error
    @broadcast.reload
    assert_equal "failed", @broadcast.status
    assert_equal 1, @broadcast.failed_count
  end

  test "a quota error puts the row back to pending until midnight UTC" do
    error = Resend::Error::RateLimitExceededError.new("Daily quota", 429, {}, name: "daily_quota_exceeded")

    travel_to Time.utc(2026, 12, 9, 15, 0) do
      with_failing_delivery(error) do
        BroadcastRecipientJob.perform_now(@recipient.id)
      end

      job = enqueued_jobs.find { |j| j[:job] == BroadcastRecipientJob }
      assert_operator Time.zone.at(job[:at]), :>=, Time.utc(2026, 12, 10)
    end

    assert_equal "pending", @recipient.reload.status
    assert_equal "sending", @broadcast.reload.status
  end

  test "a server error marks the row failed with no retry" do
    with_failing_delivery(Resend::Error::InternalServerError.new("Internal error", 500)) do
      assert_no_enqueued_jobs(only: BroadcastRecipientJob) do
        BroadcastRecipientJob.perform_now(@recipient.id)
      end
    end

    @recipient.reload
    assert_equal "failed", @recipient.status
    assert_equal "Internal error", @recipient.error
    assert_equal "failed", @broadcast.reload.status
  end

  test "the sent email is logged with the broadcast" do
    BroadcastRecipientJob.perform_now(@recipient.id)

    row = SentEmail.last
    assert_equal "BroadcastMailer", row.mailer
    assert_equal @broadcast.id, row.broadcast_id
    assert_equal @user.id, row.user_id
  end
end
