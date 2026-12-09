class SentEmail < ApplicationRecord
  # Resend webhook event => the column that keeps the first time it happened.
  EVENT_COLUMNS = {
    "email.delivered" => :delivered_at,
    "email.opened" => :opened_at,
    "email.clicked" => :clicked_at,
    "email.bounced" => :bounced_at,
    "email.complained" => :complained_at
  }.freeze

  belongs_to :user, optional: true

  scope :recent, -> { order(created_at: :desc, id: :desc) }
  # Emails Resend has reported on. Rows from before the webhook have no events.
  scope :tracked, -> { where.not(last_event: nil) }

  # Records a Resend webhook event on every row for that Resend email ID.
  # Keeps the first time of each event, so repeat opens don't move it.
  def self.record_event(email_id:, type:, at:)
    return 0 if email_id.blank? || !type.to_s.start_with?("email.")

    rows = where(message_id: email_id)
    column = EVENT_COLUMNS[type]
    rows.where(column => nil).update_all(column => at) if column
    rows.update_all(last_event: type.delete_prefix("email."))
  end
end
