require "test_helper"

class MailProviders::ResendProviderTest < ActiveSupport::TestCase
  def mail
    Mail.new(from: "mail@mail.mailpals.net", to: "ana@example.com", subject: "Hi", body: "Hello")
  end

  def deliver_raising(error)
    stub_method(Resend::Emails, :send, ->(*, **) { raise error }) do
      MailProviders::ResendProvider.new.deliver(mail)
    end
  end

  test "a send sets the message id from Resend" do
    message = mail
    stub_method(Resend::Emails, :send, ->(*, **) { { id: "re_123" } }) do
      MailProviders::ResendProvider.new.deliver(message)
    end

    assert_equal "re_123", message.message_id
  end

  test "a daily or monthly quota is refused until midnight UTC" do
    travel_to Time.utc(2026, 12, 9, 15, 0) do
      %w[daily_quota_exceeded monthly_quota_exceeded].each do |name|
        error = Resend::Error::RateLimitExceededError.new("Quota", 429, {}, name: name)
        refusal = assert_raises(MailProviders::Refused) { deliver_raising(error) }

        assert_equal :quota, refusal.kind
        assert_equal Time.utc(2026, 12, 10), refusal.retry_at
      end
    end
  end

  test "the per-second limit is refused until retry-after" do
    freeze_time do
      error = Resend::Error::RateLimitExceededError.new("Slow down", 429, { "retry-after" => "3" }, name: "rate_limit_exceeded")
      refusal = assert_raises(MailProviders::Refused) { deliver_raising(error) }

      assert_equal :rate, refusal.kind
      assert_equal 3.seconds.from_now, refusal.retry_at
    end
  end

  test "a 4xx is a rejection the next provider may try" do
    refusal = assert_raises(MailProviders::Refused) { deliver_raising(Resend::Error::InvalidRequestError.new("Bad from", 422)) }

    assert_equal :rejected, refusal.kind
  end

  test "no connection is refused for a few minutes" do
    refusal = assert_raises(MailProviders::Refused) { deliver_raising(Errno::ECONNREFUSED.new) }

    assert_equal :unavailable, refusal.kind
  end

  test "a server error is raised as is" do
    assert_raises(Resend::Error::InternalServerError) { deliver_raising(Resend::Error::InternalServerError.new("Oops", 500)) }
  end
end
