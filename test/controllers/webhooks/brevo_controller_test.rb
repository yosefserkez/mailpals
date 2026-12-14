require "test_helper"

class Webhooks::BrevoControllerTest < ActionDispatch::IntegrationTest
  TOKEN = "test-webhook-token".freeze
  MESSAGE_ID = "202612142130.82087884475@smtp-relay.mailin.fr".freeze

  setup do
    @previous = ENV["MAIL_WEBHOOK_TOKEN"]
    ENV["MAIL_WEBHOOK_TOKEN"] = TOKEN
    @email = SentEmail.create!(mailer: "CommentMailer", to: "a@example.com", message_id: MESSAGE_ID, provider: "brevo")
  end

  teardown { ENV["MAIL_WEBHOOK_TOKEN"] = @previous }

  test "events match by message-id without its brackets and keep first times" do
    post_event("delivered", at: Time.utc(2026, 12, 10, 10))
    post_event("unique_opened", at: Time.utc(2026, 12, 10, 11))
    post_event("opened", at: Time.utc(2026, 12, 10, 12))

    assert_response :ok
    @email.reload
    assert_equal "opened", @email.last_event
    assert_equal Time.utc(2026, 12, 10, 10), @email.delivered_at
    assert_equal Time.utc(2026, 12, 10, 11), @email.opened_at
  end

  test "hard bounces and spam fill their columns, and proxy opens are ignored" do
    post_event("proxy_open")
    assert_nil @email.reload.last_event

    post_event("hard_bounce")
    assert_not_nil @email.reload.bounced_at

    post_event("spam")
    assert_not_nil @email.reload.complained_at
  end

  test "a batch is an array of events" do
    post "/webhooks/brevo/#{TOKEN}", params: [ event_body("delivered"), event_body("click") ].to_json,
                                     headers: { "CONTENT_TYPE" => "application/json" }

    assert_equal "clicked", @email.reload.last_event
  end

  test "a wrong token is not found" do
    post "/webhooks/brevo/wrong", params: event_body("delivered").to_json, headers: { "CONTENT_TYPE" => "application/json" }

    assert_response :not_found
    assert_nil @email.reload.delivered_at
  end

  private

  def event_body(event, at: Time.current)
    { event: event, "message-id": "<#{MESSAGE_ID}>", email: "a@example.com", ts_event: at.to_i }
  end

  def post_event(event, at: Time.current)
    post "/webhooks/brevo/#{TOKEN}", params: event_body(event, at: at).to_json, headers: { "CONTENT_TYPE" => "application/json" }
  end
end
