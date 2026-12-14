# Receives Mailjet event callbacks (sent, open, click, bounce, spam, blocked, unsub)
# and records them on sent_emails, matched by Mailjet's MessageID. See MailWebhook.
class Webhooks::MailjetController < ApplicationController
  include MailWebhook

  def create
    webhook_events.each do |event|
      record(provider: "mailjet", email_id: event["MessageID"], type: type_for(event), at: time_for(event))
    end
    head :ok
  rescue JSON::ParserError
    head :bad_request
  end

  private

  # Mailjet's "sent" means the recipient's server took it: our "delivered".
  def type_for(event)
    case event["event"]
    when "sent" then "email.delivered"
    when "open" then "email.opened"
    when "click" then "email.clicked"
    when "bounce" then event["hard_bounce"] ? "email.bounced" : "email.delivery_delayed"
    when "spam" then "email.complained"
    when "blocked" then "email.failed"
    when "unsub" then "email.unsubscribed"
    end
  end

  def time_for(event)
    Time.zone.at(event["time"].to_i) if event["time"].present?
  end
end
