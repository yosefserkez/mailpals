# Audit record of one state-changing admin action.
class AdminAction < ApplicationRecord
  belongs_to :target, polymorphic: true, optional: true

  validates :action, :admin_user_id, :admin_email, presence: true

  scope :recent, -> { order(created_at: :desc) }

  def self.record!(admin:, action:, target: nil, details: {}, request: nil)
    create!(
      admin_user_id: admin.id,
      admin_email: admin.email,
      action: action,
      target: target,
      details: details.merge(target_label: label_for(target)).compact,
      ip_address: request&.remote_ip,
      user_agent: request&.user_agent
    )
  end

  def self.label_for(target)
    return if target.nil?

    case target
    when User then target.email
    when Club then target.title
    else
      target.try(:title) || target.try(:subject) || "#{target.class.name} ##{target.id}"
    end
  end

  # Label survives target deletion because it is snapshotted into details.
  def target_label
    details["target_label"] || (target_type && "#{target_type} ##{target_id}")
  end
end
