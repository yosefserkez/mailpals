# Receives Brevo transactional events and records them on sent_emails, matched by
# Brevo's message-id (stored without its <>). Proxy opens (mail apps that fetch every
# image) are ignored. See MailWebhook.
class Webhooks::BrevoController < ApplicationController
  include MailWebhook

  TYPES = {
    "request" => "email.sent",
    "delivered" => "email.delivered",
    "opened" => "email.opened",
    "unique_opened" => "email.opened",
    "click" => "email.clicked",
    "hard_bounce" => "email.bounced",
    "invalid_email" => "email.bounced",
    "soft_bounce" => "email.delivery_delayed",
    "deferred" => "email.delivery_delayed",
    "blocked" => "email.failed",
    "error" => "email.failed",
    "spam" => "email.complained",
    "unsubscribed" => "email.unsubscribed"
  }.freeze

  def create
    webhook_events.each do |event|
      email_id = event["message-id"].to_s.delete_prefix("<").delete_suffix(">")
      at = Time.zone.at(event["ts_event"].to_i) if event["ts_event"].present?
      record(provider: "brevo", email_id: email_id, type: TYPES[event["event"]], at: at)
    end
    head :ok
  rescue JSON::ParserError
    head :bad_request
  end
end
