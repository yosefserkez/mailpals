require "test_helper"

class MailDeliveryJobTest < ActiveJob::TestCase
  include ActionMailer::TestHelper

  # Delivery method that raises the configured error, standing in for the providers.
  class FailingDelivery
    cattr_accessor :error

    def initialize(_settings) = nil

    def deliver!(_mail)
      raise error
    end
  end
  ActionMailer::Base.add_delivery_method :failing_resend, FailingDelivery

  setup { @user = create_user }

  def all_refused(kind, retry_at: nil)
    MailProviders::AllRefused.new([ MailProviders::Refused.new("Limit hit", provider: "resend", kind: kind, retry_at: retry_at) ])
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
      with_failing_delivery(all_refused(:quota, retry_at: MailProviders.next_midnight_utc)) do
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
    job.executions = MailLimitRetry::MAX_ATTEMPTS - 1

    with_failing_delivery(all_refused(:quota, retry_at: 1.day.from_now)) do
      assert_no_enqueued_jobs(only: MailDeliveryJob) do
        assert_raises(MailProviders::AllRefused) { job.perform_now }
      end
    end
  end

  test "an email every provider rejected raises at once, with no retry" do
    with_failing_delivery(all_refused(:rejected)) do
      assert_no_enqueued_jobs(only: MailDeliveryJob) do
        assert_raises(MailProviders::AllRefused) { password_reset_job.perform_now }
      end
    end
  end
end

class MailLimitRetryTest < ActiveSupport::TestCase
  NOW = Time.utc(2026, 12, 9, 23, 0)

  def all_refused(*refusals)
    MailProviders::AllRefused.new(refusals)
  end

  def refused(kind, retry_at: nil, provider: "resend")
    MailProviders::Refused.new("Limit hit", provider: provider, kind: kind, retry_at: retry_at)
  end

  test "a rate limit waits until the time the provider gave" do
    wait = MailLimitRetry.wait_for(all_refused(refused(:rate, retry_at: NOW + 3)), 1, now: NOW)

    assert_in_delta 3.5, wait.to_f, 0.5
  end

  test "a rate limit with no time backs off on the attempt count" do
    wait = MailLimitRetry.wait_for(all_refused(refused(:rate)), 3, now: NOW)

    assert_in_delta 9.5, wait.to_f, 0.5
  end

  test "a spent quota waits until the reset plus jitter" do
    wait = MailLimitRetry.wait_for(all_refused(refused(:quota, retry_at: NOW + 1.hour)), 1, now: NOW)

    assert_operator wait, :>=, 1.hour
    assert_operator wait, :<, 1.hour + MailLimitRetry::QUOTA_JITTER
  end

  test "the earliest provider time wins" do
    error = all_refused(refused(:quota, retry_at: NOW + 1.hour), refused(:rate, retry_at: NOW + 2, provider: "brevo"))

    assert_in_delta 2.5, MailLimitRetry.wait_for(error, 1, now: NOW).to_f, 0.5
  end

  test "a rejection by every provider has no wait" do
    assert_nil MailLimitRetry.wait_for(all_refused(refused(:rejected)), 1, now: NOW)
    assert_nil MailLimitRetry.wait_for(all_refused, 1, now: NOW)
  end
end
