class IssueReminderJob < ApplicationJob
  queue_as :default

  def perform(issue_id, interval)
    issue = Issue.find_by(id: issue_id)
    return unless issue&.club&.active?

    issue.send_reminder_emails(interval)
  end
end
