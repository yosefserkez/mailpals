class IssueDeliveryJob < ApplicationJob
  queue_as :default

  def perform(issue_id)
    issue = Issue.find_by(id: issue_id)
    return unless issue&.club&.active?

    issue.deliver
  end
end
