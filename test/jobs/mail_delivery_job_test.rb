require "test_helper"

class MailDeliveryJobTest < ActiveJob::TestCase
  include ActionMailer::TestHelper

  # Delivery method that raises the configured error, standing in for Resend.
  class FailingDelivery
    cattr_accessor :error

    def initialize(_settings) = nil

    def deliver!(_mail)
      raise error
    end
  end
  ActionMailer::Base.add_delivery_method :failing_resend, FailingDelivery

  setup { @user = create_user }

  def limit_error(name, headers = {})
    Resend::Error::RateLimitExceededError.new("Limit hit", 429, headers, name: name)
  end

  def password_reset_job
    MailDeliveryJob.new("UserMailer", "password_reset", "deliver_now", params: { user: @user }, args: [])
  end

  def with_failing_delivery(error)
    FailingDelivery.error = error
    previous = UserMailer.delivery_method
    UserMailer.delivery_method = :failing_resend
    yield
  ensure
    UserMailer.delivery_method = previous
  end

  test "deliver_later uses the retrying job" do
    assert_enqueued_jobs 1, only: MailDeliveryJob do
      UserMailer.with(user: @user).password_reset.deliver_later
    end
  end

  test "an email whose record is gone is discarded, not failed" do
    UserMailer.with(user: @user).password_reset.deliver_later
    @user.destroy!

    assert_nothing_raised { perform_enqueued_jobs(only: MailDeliveryJob) }
    assert_no_emails
  end

  test "a daily quota error retries after midnight UTC" do
    travel_to Time.utc(2026, 12, 9, 15, 0) do
      with_failing_delivery(limit_error("daily_quota_exceeded")) do
        password_reset_job.perform_now
        job = enqueued_jobs.find { |j| j[:job] == MailDeliveryJob }

        assert job, "expected a retry"
        at = Time.zone.at(job[:at])
        assert_operator at, :>=, Time.utc(2026, 12, 10)
        assert_operator at, :<=, Time.utc(2026, 12, 10, 0, 30)
      end
    end
  end

  test "a quota error on the last attempt raises, so the job lands in failed executions" do
    job = password_reset_job
    job.executions = ResendLimitRetry::MAX_ATTEMPTS - 1

    with_failing_delivery(limit_error("monthly_quota_exceeded")) do
      assert_no_enqueued_jobs(only: MailDeliveryJob) do
        assert_raises(Resend::Error::RateLimitExceededError) { job.perform_now }
      end
    end
  end
end

class ResendLimitRetryTest < ActiveSupport::TestCase
  NOW = Time.utc(2026, 12, 9, 23, 0)

  def limit_error(name, headers = {})
    Resend::Error::RateLimitExceededError.new("Limit hit", 429, headers, name: name)
  end

  test "rate limit waits for retry-after" do
    wait = ResendLimitRetry.wait_for(limit_error("rate_limit_exceeded", "retry-after" => "3"), 1, now: NOW)

    assert_in_delta 3.5, wait.to_f, 0.5
  end

  test "rate limit with no headers backs off on the attempt count" do
    wait = ResendLimitRetry.wait_for(limit_error("rate_limit_exceeded"), 3, now: NOW)

    assert_in_delta 9.5, wait.to_f, 0.5
  end

  test "daily and monthly quotas wait until midnight UTC plus jitter" do
    %w[daily_quota_exceeded monthly_quota_exceeded].each do |name|
      wait = ResendLimitRetry.wait_for(limit_error(name, "retry-after" => "1"), 1, now: NOW)

      assert_operator wait, :>=, 1.hour
      assert_operator wait, :<, 1.hour + ResendLimitRetry::QUOTA_JITTER
    end
  end
end
