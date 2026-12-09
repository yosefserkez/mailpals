require "test_helper"

class Admin::EmailStatsTest < ActiveSupport::TestCase
  setup { SentEmail.delete_all }

  test "rates count only emails Resend reported on" do
    send_email("IssueMailer", last_event: "opened", delivered_at: 1.hour.ago, opened_at: 1.hour.ago)
    send_email("IssueMailer", last_event: "delivered", delivered_at: 1.hour.ago)
    send_email("UserMailer", last_event: "bounced", bounced_at: 1.hour.ago)
    send_email("UserMailer") # from before the webhook
    send_email("IssueMailer", last_event: "delivered", delivered_at: 40.days.ago, created_at: 40.days.ago)

    summary = Admin::EmailStats.new.summary
    assert_equal 4, summary[:sent]
    assert_equal 3, summary[:tracked]
    assert_in_delta 66.7, summary[:delivered_rate]
    assert_in_delta 33.3, summary[:opened_rate]
    assert_in_delta 33.3, summary[:bounced_rate]

    mailers = Admin::EmailStats.new.by_mailer.to_h
    assert_equal 100.0, mailers["IssueMailer"][:delivered_rate]
    assert_equal 2, mailers["UserMailer"][:sent]
  end

  test "rates are blank before any event arrives" do
    send_email("IssueMailer")
    stats = Admin::EmailStats.new
    assert_nil stats.summary[:delivered_rate]
    assert_nil stats.tracking_since
  end

  private

  def send_email(mailer, **attributes)
    SentEmail.create!(mailer: mailer, to: "a@example.com", **attributes)
  end
end
