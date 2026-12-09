# Preview all emails at http://localhost:3000/rails/mailers/reply_reminder_mailer
class ReplyReminderMailerPreview < ActionMailer::Preview
  def reply_reminder
    issue = sample_issue
    IssueMailer.reply_reminder(issue.club.members.active.last, issue)
  end

  def reply_reminder_final
    issue = sample_issue
    IssueMailer.reply_reminder(issue.club.members.active.last, issue, final: true)
  end

  private

  def sample_issue
    Issue.in_progress.joins(:club).merge(Club.active).first || Issue.unsent.last
  end
end
