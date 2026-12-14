# Shared by the Mailjet and Brevo webhooks. Neither signs its requests on our plans, so
# each webhook URL carries a secret token (MAIL_WEBHOOK_TOKEN): /webhooks/<provider>/:token.
# Without the env var the endpoints are off. Register the URLs with
# `bin/rails mail:webhooks` (lib/tasks/mail_webhooks.rake).
module MailWebhook
  extend ActiveSupport::Concern

  included do
    skip_before_action :authenticate
    skip_forgery_protection
    before_action :verify_webhook_token
  end

  def self.token
    ENV["MAIL_WEBHOOK_TOKEN"].presence
  end

  private

  def verify_webhook_token
    token = MailWebhook.token
    head :not_found unless token && ActiveSupport::SecurityUtils.secure_compare(params[:token].to_s, token)
  end

  # Both providers can batch events into a JSON array.
  def webhook_events
    data = JSON.parse(request.raw_post)
    data.is_a?(Array) ? data : [ data ]
  end

  def record(provider:, email_id:, type:, at:)
    return if type.nil?

    SentEmail.record_event(provider: provider, email_id: email_id, type: type, at: at || Time.current)
  end
end
