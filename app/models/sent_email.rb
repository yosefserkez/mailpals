class SentEmail < ApplicationRecord
  # Resend webhook event => the column that keeps the first time it happened.
  EVENT_COLUMNS = {
    "email.delivered" => :delivered_at,
    "email.opened" => :opened_at,
    "email.clicked" => :clicked_at,
    "email.bounced" => :bounced_at,
    "email.complained" => :complained_at
  }.freeze

  # Mail scanners open every link within seconds of delivery. Clicks sooner than
  # this after sending are not counted.
  SCANNER_WINDOW = 1.minute

  belongs_to :user, optional: true

  scope :recent, -> { order(created_at: :desc, id: :desc) }
  # Emails Resend has reported on. Rows from before the webhook have no events.
  scope :tracked, -> { where.not(last_event: nil) }

  # Records a provider's webhook event on every row for that provider's email ID. Types
  # use Resend's names ("email.delivered"); the Mailjet and Brevo webhooks map theirs.
  # Keeps the first time of each event, so repeat opens don't move it. Rows from before
  # the provider column are Resend's.
  def self.record_event(email_id:, type:, at:, provider: "resend")
    return 0 if email_id.blank? || !type.to_s.start_with?("email.")

    rows = where(message_id: email_id.to_s, provider: provider == "resend" ? [ "resend", nil ] : provider)
    column = EVENT_COLUMNS[type]
    rows.where(column => nil).update_all(column => at) if column
    rows.update_all(last_event: type.delete_prefix("email."))
  end

  # Records the first click on a link from this email (see ApplicationMailer#url_options).
  def self.record_click(token, at: Time.current)
    return 0 if token.blank?

    where(click_token: token.to_s.first(64), clicked_at: nil)
      .where(created_at: ...(at - SCANNER_WINDOW))
      .update_all(clicked_at: at)
  end
end
