# One user's copy of a broadcast. Status moves only through conditional
# updates, so each copy is sent at most once:
#   pending -> sending -> sent | failed
#   pending -> skipped (opted out), sending -> unknown (stalled; never resent)
#   sending -> pending only after a rate limit, when Resend accepted nothing
class BroadcastRecipient < ApplicationRecord
  STATUSES = %w[pending sending sent failed skipped unknown].freeze

  belongs_to :broadcast
  belongs_to :user

  validates :status, inclusion: { in: STATUSES }

  scope :pending, -> { where(status: "pending") }

  # True when this call moved the row from pending to sending.
  def claim!
    transition!(from: "pending", to: "sending")
  end

  def release!
    transition!(from: "sending", to: "pending")
  end

  def mark_sent!
    transition!(from: "sending", to: "sent", sent_at: Time.current) &&
      Broadcast.update_counters(broadcast_id, sent_count: 1)
  end

  def mark_skipped!
    transition!(from: "sending", to: "skipped")
  end

  def mark_failed!(message, from: "sending")
    transition!(from: from, to: "failed", error: message.to_s.truncate(1000)) &&
      Broadcast.update_counters(broadcast_id, failed_count: 1)
  end

  private

  def transition!(from:, to:, **attributes)
    changed = self.class.where(id: id, status: from)
                  .update_all(attributes.merge(status: to, updated_at: Time.current)) == 1
    reload if changed
    changed
  end
end
