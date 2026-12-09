require "test_helper"

class Webhooks::ResendControllerTest < ActionDispatch::IntegrationTest
  SECRET = "whsec_#{Base64.strict_encode64('test-signing-secret-32-bytes!!!!')}".freeze

  setup do
    @previous = ENV["RESEND_WEBHOOK_SECRET"]
    ENV["RESEND_WEBHOOK_SECRET"] = SECRET
    @email = SentEmail.create!(mailer: "IssueMailer", action: "deliver_issue", to: "a@example.com", message_id: "re_123")
  end

  teardown { ENV["RESEND_WEBHOOK_SECRET"] = @previous }

  test "a signed event records its first time and the last event" do
    post_event("email.delivered", at: "2026-12-10T10:00:00Z")
    post_event("email.opened", at: "2026-12-10T11:00:00Z")
    post_event("email.opened", at: "2026-12-10T12:00:00Z")

    @email.reload
    assert_equal "opened", @email.last_event
    assert_equal Time.utc(2026, 12, 10, 10), @email.delivered_at
    assert_equal Time.utc(2026, 12, 10, 11), @email.opened_at, "a repeat open keeps the first time"
  end

  test "events with no matching email are accepted and ignored" do
    post_event("email.bounced", email_id: "re_unknown")
    assert_response :ok
    assert_nil @email.reload.last_event
  end

  test "a bad signature is rejected" do
    post_event("email.delivered", signature: "v1,#{Base64.strict_encode64('nope')}")
    assert_response :unauthorized
    assert_nil @email.reload.delivered_at
  end

  test "the endpoint is off without a secret" do
    ENV.delete("RESEND_WEBHOOK_SECRET")
    post_event("email.delivered")
    assert_response :not_found
  end

  private

  def post_event(type, email_id: "re_123", at: Time.current.iso8601, signature: nil)
    body = { type: type, created_at: at, data: { email_id: email_id } }.to_json
    id = "msg_#{SecureRandom.hex(4)}"
    timestamp = Time.now.to_i.to_s
    key = Base64.strict_decode64(SECRET.delete_prefix("whsec_"))
    signature ||= "v1,#{Base64.strict_encode64(OpenSSL::HMAC.digest('sha256', key, "#{id}.#{timestamp}.#{body}"))}"
    post resend_webhook_path, params: body, headers: {
      "Content-Type" => "application/json", "svix-id" => id, "svix-timestamp" => timestamp, "svix-signature" => signature
    }
  end
end
