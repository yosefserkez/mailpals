class IssueMailer < ApplicationMailer
  helper IssuesHelper

  def reply_reminder(member, issue)
    @member = member
    @issue = issue
    @club = issue.club
    log_recipient @member.user
    mail to: @member.email, subject: "#{@club.title}: #{@issue.title} is open for replies"
  end

  def deliver_issue(member, issue)
    @member = member
    @issue = issue
    @club = issue.club
    @answers = @issue.enabled_answers.where(member: @club.visible_members(@member))
    @unsubscribe_token = @member.generate_token_for(:club_unsubscribe)
    log_recipient @member.user
    mail to: @member.email, subject: "#{@club.title}"
  end
end
