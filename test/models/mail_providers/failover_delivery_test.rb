require "test_helper"

class MailProviders::FailoverDeliveryTest < ActiveSupport::TestCase
  # A provider that records sends, or raises what it's told to.
  class FakeProvider
    attr_reader :name, :sent

    def initialize(name, error: nil, accepts: true)
      @name = name
      @error = error
      @accepts = accepts
      @sent = []
    end

    def accepts?(_mail)
      @accepts
    end

    def deliver(mail)
      raise @error if @error

      @sent << mail
      mail.message_id = "#{name}-id"
      mail
    end
  end

  def mail
    Mail.new(from: "mail@mail.mailpals.net", to: "ana@example.com", subject: "Hi", body: "Hello")
  end

  def refused(kind, retry_at: nil, provider: "resend")
    MailProviders::Refused.new("no", provider: provider, kind: kind, retry_at: retry_at)
  end

  test "the first provider sends and the rest are not called" do
    resend = FakeProvider.new("resend")
    brevo = FakeProvider.new("brevo")
    message = mail

    MailProviders::FailoverDelivery.new([ resend, brevo ]).deliver!(message)

    assert_equal 1, resend.sent.size
    assert_empty brevo.sent
    assert_equal "resend", message[MailProviders::FailoverDelivery::PROVIDER_HEADER].value
  end

  test "a spent quota moves the email to the next provider and skips the first until the reset" do
    travel_to Time.utc(2026, 12, 9, 15, 0) do
      midnight = MailProviders.next_midnight_utc
      resend = FakeProvider.new("resend", error: refused(:quota, retry_at: midnight))
      brevo = FakeProvider.new("brevo")
      delivery = MailProviders::FailoverDelivery.new([ resend, brevo ])

      message = mail
      delivery.deliver!(message)

      assert_equal 1, brevo.sent.size
      assert_equal "brevo", message[MailProviders::FailoverDelivery::PROVIDER_HEADER].value
      assert_equal "brevo-id", message.message_id
      assert_equal midnight, MailProviders::Spent.until("resend")

      # The next email doesn't ask Resend.
      quiet = FakeProvider.new("resend")
      MailProviders::FailoverDelivery.new([ quiet, brevo ]).deliver!(mail)
      assert_empty quiet.sent
      assert_equal 2, brevo.sent.size
    end

    travel_to Time.utc(2026, 12, 10, 0, 1) do
      assert_nil MailProviders::Spent.until("resend")
    end
  end

  test "a rate limit or a rejection moves on without marking the provider spent" do
    [ :rate, :rejected, :unavailable ].each do |kind|
      brevo = FakeProvider.new("brevo")
      MailProviders::FailoverDelivery.new([ FakeProvider.new("resend", error: refused(kind, retry_at: 1.minute.from_now)), brevo ]).deliver!(mail)

      assert_equal 1, brevo.sent.size, kind
      assert_nil MailProviders::Spent.until("resend"), kind
    end
  end

  test "an error that may mean the mail went out is raised and the next provider is not called" do
    brevo = FakeProvider.new("brevo")
    resend = FakeProvider.new("resend", error: Net::ReadTimeout.new)

    assert_raises(Net::ReadTimeout) { MailProviders::FailoverDelivery.new([ resend, brevo ]).deliver!(mail) }
    assert_empty brevo.sent
  end

  test "when every provider refuses, AllRefused carries the earliest retry time" do
    soon = 30.seconds.from_now
    later = 2.hours.from_now
    delivery = MailProviders::FailoverDelivery.new([
      FakeProvider.new("resend", error: refused(:quota, retry_at: later)),
      FakeProvider.new("brevo", error: refused(:rate, retry_at: soon, provider: "brevo"))
    ])

    error = assert_raises(MailProviders::AllRefused) { delivery.deliver!(mail) }
    assert error.retryable?
    assert_equal soon, error.retry_at
    assert_includes error.message, "resend: no"
    assert_includes error.message, "brevo: no"
  end

  test "a provider that doesn't take the email is skipped, and the job waits for the others" do
    later = 2.hours.from_now
    picky = FakeProvider.new("brevo", accepts: false)
    delivery = MailProviders::FailoverDelivery.new([ FakeProvider.new("resend", error: refused(:quota, retry_at: later)), picky ])

    error = assert_raises(MailProviders::AllRefused) { delivery.deliver!(mail) }
    assert_empty picky.sent
    assert_equal later, error.retry_at
  end

  test "with no providers, AllRefused is not retryable" do
    error = assert_raises(MailProviders::AllRefused) { MailProviders::FailoverDelivery.new([]).deliver!(mail) }

    assert_not error.retryable?
  end
end
