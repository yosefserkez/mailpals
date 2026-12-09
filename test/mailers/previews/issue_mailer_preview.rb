# Preview all emails at http://localhost:3000/rails/mailers/issue_mailer
# The next-issue block shows an answer link when the club's next issue is already open,
# and the open date otherwise. Edit that issue's open_at locally to see both.
class IssueMailerPreview < ActionMailer::Preview
  def deliver_issue
    issue = Issue.sent.joins(:club).merge(Club.active).first || Issue.last
    IssueMailer.deliver_issue(issue.club.members.active.first, issue)
  end
end
