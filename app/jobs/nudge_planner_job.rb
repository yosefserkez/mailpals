# Every hour: give each member with nudges on the chance of one answer nudge
# (NudgePlanner). Nothing is queued ahead of time, so each run sees things as they are.
class NudgePlannerJob < ApplicationJob
  queue_as :default

  def perform
    return unless PushSubscription.enabled?

    User.where(id: PushSubscription.select(:user_id)).find_each do |user|
      NudgePlanner.new(user).run!
    rescue StandardError => error
      Rails.error.report(error, handled: true, context: { nudge_planner_user_id: user.id })
    end
  end
end
