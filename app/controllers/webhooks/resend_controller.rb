# Receives Resend email events (delivered, opened, bounced, ...) and records them
# on sent_emails. Resend signs each request with Svix. Set RESEND_WEBHOOK_SECRET
# to the webhook's signing secret; without it this endpoint is off.
class Webhooks::ResendController < ApplicationController
  skip_before_action :authenticate
  skip_forgery_protection

  def create
    secret = ENV["RESEND_WEBHOOK_SECRET"].presence
    return head :not_found unless secret

    payload = request.raw_post
    Resend::Webhooks.verify(
      payload: payload,
      headers: {
        svix_id: request.headers["svix-id"],
        svix_timestamp: request.headers["svix-timestamp"],
        svix_signature: request.headers["svix-signature"]
      },
      webhook_secret: secret
    )

    event = JSON.parse(payload)
    SentEmail.record_event(
      email_id: event.dig("data", "email_id"),
      type: event["type"],
      at: Time.zone.parse(event["created_at"].to_s) || Time.current
    )
    head :ok
  rescue JSON::ParserError
    head :bad_request
  rescue RuntimeError => e
    # Resend::Webhooks.verify raises a plain RuntimeError on a bad signature.
    Rails.logger.warn("Resend webhook rejected: #{e.message}")
    head :unauthorized
  end
end
