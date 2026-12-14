require "test_helper"

class MailProviders::MonitorTest < ActiveSupport::TestCase
  admin_emails "admin@example.com"

  # Records what Rails.error receives during the block.
  class Reports
    attr_reader :errors

    def initialize = @errors = []

    def report(error, handled:, severity:, context:, source: nil)
      @errors << [ error, severity, context ]
    end
  end

  def capture_reports
    reports = Reports.new
    Rails.error.subscribe(reports)
    yield
    reports.errors
  ensure
    Rails.error.unsubscribe(reports)
  end

  def fake_provider(name, &deliver)
    provider = Object.new
    provider.define_singleton_method(:name) { name }
    provider.define_singleton_method(:accepts?) { |_mail| true }
    provider.define_singleton_method(:deliver, &deliver)
    provider
  end

  def refused(kind, provider: "resend", retry_at: nil)
    MailProviders::Refused.new("no", provider: provider, kind: kind, retry_at: retry_at)
  end

  test "a spent quota alerts the admins once a day per provider and is counted" do
    assert_enqueued_emails 1 do
      MailProviders::Monitor.refused(refused(:quota, retry_at: 3.hours.from_now))
      MailProviders::Monitor.refused(refused(:quota, retry_at: 3.hours.from_now))
    end
    assert_equal 2, MailProviders::Monitor.counts.dig("resend", :quota)

    assert_enqueued_emails(1) { MailProviders::Monitor.refused(refused(:quota, provider: "mailjet")) }
  end

  test "rate limits are only counted" do
    reports = capture_reports do
      assert_no_enqueued_emails { MailProviders::Monitor.refused(refused(:rate)) }
    end

    assert_empty reports
    assert_equal 1, MailProviders::Monitor.counts.dig("resend", :rate)
  end

  test "no connection and rejections are reported to Rails.error" do
    reports = capture_reports do
      MailProviders::Monitor.refused(refused(:unavailable, provider: "mailjet"))
      MailProviders::Monitor.refused(refused(:rejected, provider: "brevo"))
    end

    assert_equal [ [ :warning, { provider: "mailjet", kind: :unavailable } ], [ :warning, { provider: "brevo", kind: :rejected } ] ],
                 reports.map { |_, severity, context| [ severity, context ] }
  end

  test "skips are not counted" do
    MailProviders::Monitor.refused(refused(:skipped, provider: "brevo"))

    assert MailProviders::Monitor.counts.fetch("brevo").values.all?(&:zero?)
  end

  test "every provider refusing is an error and an alert" do
    error = MailProviders::AllRefused.new([ refused(:quota, retry_at: 1.hour.from_now) ])
    reports = capture_reports do
      assert_enqueued_emails(1) { MailProviders::Monitor.all_refused(error) }
    end

    assert_equal [ :error ], reports.map(&:second)
    assert_equal 1, MailProviders::Monitor.counts.dig("all", :refused)
  end

  test "refusals are one error per provider and kind, whatever their text" do
    MailProviders::Monitor.refused(MailProviders::Refused.new("no at 10:00", provider: "mailjet", kind: :unavailable))
    MailProviders::Monitor.refused(MailProviders::Refused.new("no at 10:05", provider: "mailjet", kind: :unavailable))
    2.times { |i| MailProviders::Monitor.all_refused(MailProviders::AllRefused.new([ refused(:quota, retry_at: (i + 1).hours.from_now) ])) }

    assert_equal 2, SolidErrors::Error.count
    assert_equal 4, SolidErrors::Occurrence.count
  end

  test "a provider error during delivery alerts the admins and is raised" do
    failing = Object.new
    failing.define_singleton_method(:name) { "mailjet" }
    failing.define_singleton_method(:accepts?) { |_mail| true }
    failing.define_singleton_method(:deliver) { |_mail| raise MailProviders::MailjetProvider::Error, "HTTP 502" }
    mail = Mail.new(from: "mail@mail.mailpals.net", to: "a@example.com", subject: "Hi", body: "Hello")

    assert_enqueued_emails 1 do
      assert_raises(MailProviders::MailjetProvider::Error) { MailProviders::FailoverDelivery.new([ failing ]).deliver!(mail) }
    end
    assert_equal 1, MailProviders::Monitor.counts.dig("mailjet", :failed)
  end

  test "a broken monitor never stops a delivery" do
    sent = []
    sender = fake_provider("mailjet") { |mail| sent << mail }
    refusal = refused(:quota, retry_at: 1.hour.from_now)
    first = fake_provider("resend") { |_mail| raise refusal }
    mail = Mail.new(from: "mail@mail.mailpals.net", to: "a@example.com", subject: "Hi", body: "Hello")

    stub_method(MailProviders::Monitor, :refused, ->(*) { raise "monitor down" }) do
      MailProviders::FailoverDelivery.new([ first, sender ]).deliver!(mail)
    end

    assert_equal 1, sent.size
  end
end
