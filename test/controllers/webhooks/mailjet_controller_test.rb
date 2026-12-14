require "test_helper"

class Webhooks::MailjetControllerTest < ActionDispatch::IntegrationTest
  TOKEN = "test-webhook-token".freeze

  setup do
    @previous = ENV["MAIL_WEBHOOK_TOKEN"]
    ENV["MAIL_WEBHOOK_TOKEN"] = TOKEN
    @email = SentEmail.create!(mailer: "CommentMailer", to: "a@example.com", message_id: "1152921547879287282", provider: "mailjet")
  end

  teardown { ENV["MAIL_WEBHOOK_TOKEN"] = @previous }

  test "a batch of events records first times and the last event" do
    post_events(
      { event: "sent", time: Time.utc(2026, 12, 10, 10).to_i, MessageID: 1152921547879287282 },
      { event: "open", time: Time.utc(2026, 12, 10, 11).to_i, MessageID: 1152921547879287282 },
      { event: "open", time: Time.utc(2026, 12, 10, 12).to_i, MessageID: 1152921547879287282 }
    )

    assert_response :ok
    @email.reload
    assert_equal "opened", @email.last_event
    assert_equal Time.utc(2026, 12, 10, 10), @email.delivered_at
    assert_equal Time.utc(2026, 12, 10, 11), @email.opened_at
  end

  test "a single event, a hard bounce, a soft bounce and a spam report" do
    post_events({ event: "bounce", hard_bounce: false, time: 1, MessageID: 1152921547879287282 })
    assert_equal "delivery_delayed", @email.reload.last_event
    assert_nil @email.bounced_at

    post_events({ event: "bounce", hard_bounce: true, time: 2, MessageID: 1152921547879287282 })
    assert_not_nil @email.reload.bounced_at

    post_events({ event: "spam", time: 3, MessageID: 1152921547879287282 })
    assert_not_nil @email.reload.complained_at
  end

  test "an event only updates the email Mailjet sent" do
    resend_row = SentEmail.create!(mailer: "CommentMailer", to: "b@example.com", message_id: "1152921547879287282", provider: "resend")

    post_events({ event: "sent", time: 1, MessageID: 1152921547879287282 })

    assert_not_nil @email.reload.delivered_at
    assert_nil resend_row.reload.delivered_at
  end

  test "a wrong token or no token setting is not found" do
    post "/webhooks/mailjet/wrong", params: [ { event: "sent", MessageID: 1 } ].to_json, headers: { "CONTENT_TYPE" => "application/json" }
    assert_response :not_found

    ENV.delete("MAIL_WEBHOOK_TOKEN")
    post_events({ event: "sent", MessageID: 1 })
    assert_response :not_found
  end

  private

  def post_events(*events)
    body = events.one? ? events.first : events
    post "/webhooks/mailjet/#{TOKEN}", params: body.to_json, headers: { "CONTENT_TYPE" => "application/json" }
  end
end
