# A marketing email sent to a segment of users. Each recipient gets at most
# one copy, even after a double click, a retry or a crash:
# - Only one conditional update can move a draft to sending.
# - Recipient rows are unique per user and claimed one at a time.
# - A row stuck in sending is marked unknown on resume and never resent.
class Broadcast < ApplicationRecord
  STATUSES = %w[draft sending sent failed].freeze
  STALE_AFTER = 10.minutes
  # Spacing between recipient jobs keeps broadcast traffic under Resend's
  # per-second limit and leaves room for transactional mail.
  SEND_SPACING = 0.6.seconds

  belongs_to :created_by, class_name: "User", optional: true
  has_many :recipients, class_name: "BroadcastRecipient", dependent: :delete_all

  validates :subject, :body, presence: true
  validates :segment, inclusion: { in: Broadcast::Segment::KEYS }
  validates :segment_days, numericality: { only_integer: true, greater_than: 0 }, allow_nil: true
  validates :status, inclusion: { in: STATUSES }

  scope :recent, -> { order(created_at: :desc) }

  STATUSES.each do |name|
    define_method(:"#{name}?") { status == name }
  end

  def recipient_scope
    Broadcast::Segment.users(segment, days: segment_days)
  end

  def recipient_count
    recipient_scope.count
  end

  def segment_label
    Broadcast::Segment.label(segment, days: segment_days)
  end

  # The only way to start a send. False when another request already claimed it.
  def claim_for_sending!
    now = Time.current
    claimed = self.class.where(id: id, status: "draft")
                  .update_all(status: "sending", started_at: now, updated_at: now) == 1
    reload if claimed
    claimed
  end

  # Inserts one pending row per user in the segment. Runs once: later joiners
  # are not added on retry or resume.
  def build_recipients!
    return if recipients_built_at

    now = Time.current
    recipient_scope.in_batches(of: 1000) do |users|
      rows = users.pluck(:id).map do |user_id|
        { broadcast_id: id, user_id: user_id, status: "pending", created_at: now, updated_at: now }
      end
      BroadcastRecipient.insert_all(rows, unique_by: %i[broadcast_id user_id]) if rows.any?
    end
    update_columns(recipients_built_at: now, recipients_count: recipients.count, updated_at: now)
  end

  def enqueue_pending_recipients!
    recipients.pending.order(:id).pluck(:id).each_with_index do |recipient_id, index|
      BroadcastRecipientJob.set(wait: index * SEND_SPACING).perform_later(recipient_id)
    end
  end

  # Moves a sending broadcast to sent (or failed when nothing was sent) once no
  # row is pending or freshly sending. Conditional, so two finishing jobs
  # cannot both finalize.
  def finalize!
    open_rows = BroadcastRecipient.where(broadcast_id: id)
                                  .where("status = 'pending' OR (status = 'sending' AND updated_at > ?)", STALE_AFTER.ago)
    now = Time.current
    self.class.where(id: id, status: "sending").where.not(recipients_built_at: nil)
        .where(open_rows.arel.exists.not)
        .update_all([ "status = CASE WHEN sent_count > 0 THEN 'sent' ELSE 'failed' END, finished_at = ?, updated_at = ?", now, now ])
  end

  # Restarts a failed or stalled send for the rows still pending. Rows stuck in
  # sending may already have been delivered, so they become unknown instead.
  def resume!
    now = Time.current
    resumed = self.class.where(id: id, status: %w[sending failed])
                  .update_all(status: "sending", finished_at: nil, updated_at: now) == 1
    return false unless resumed

    recipients.where(status: "sending").where(updated_at: ...STALE_AFTER.ago)
              .update_all(status: "unknown", updated_at: now)
    reload
    BroadcastDeliveryJob.perform_later(self)
    true
  end

  # Shown to admins when a send has failed or looks stalled.
  def resumable?
    return true if failed?
    return false unless sending? && started_at && started_at < STALE_AFTER.ago

    !recipients.where(updated_at: STALE_AFTER.ago..).exists?
  end

  def status_counts
    recipients.group(:status).count
  end
end
