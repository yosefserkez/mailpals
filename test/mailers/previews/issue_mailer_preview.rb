# Preview all emails at http://localhost:3000/rails/mailers/issue_mailer
# The two previews differ in the next-issue block: with an open next issue it ends in an
# answer link; with a next issue that opens later it shows the open date instead.
class IssueMailerPreview < ActionMailer::Preview
  def deliver_issue_next_open
    preview_for { |next_issue| next_issue.open_at <= Time.current }
  end

  def deliver_issue_next_not_open
    preview_for { |next_issue| next_issue.open_at > Time.current }
  end

  private

  def preview_for
    issue = Issue.where.not(sent_at: nil).order(sent_at: :desc).find do |sent|
      next_issue = sent.club.issues.unsent.order(:deliver_at).first
      next_issue && yield(next_issue)
    end
    issue ||= Issue.where.not(sent_at: nil).last || Issue.last # seeds may lack the wanted case
    IssueMailer.deliver_issue(issue.club.members.active.first, issue)
  end
end
