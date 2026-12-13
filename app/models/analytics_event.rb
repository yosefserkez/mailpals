# First-party product analytics: one row per named event. Member answers and clicks stay
# in our own database. Recording never blocks the request that triggers it.
class AnalyticsEvent < ApplicationRecord
  NAMES = %w[
    answer_link_opened
    answer_link_saved
    answer_link_dead
    answer_sign_in_wall
    push_reminder_opened
    push_issue_opened
    push_comment_opened
    push_answer_saved
    push_nudge_opened
    push_nudge_declined
  ].freeze

  validates :name, inclusion: { in: NAMES }

  def self.record(name, user: nil, member: nil, club: nil, issue: nil)
    raise ArgumentError, "unknown analytics event: #{name}" unless NAMES.include?(name)

    create!(
      name: name,
      user_id: user&.id || member&.user_id,
      member_id: member&.id,
      club_id: club&.id || member&.club_id || issue&.club_id,
      issue_id: issue&.id
    )
  rescue ActiveRecord::ActiveRecordError => e
    Rails.error.report(e, handled: true, context: { analytics_event: name })
    nil
  end
end
