class IssueMailer < ApplicationMailer
  helper IssuesHelper

  def reply_reminder(member, issue)
    @member = member
    @issue = issue
    @club = issue.club
    return unless deliverable? && still_unanswered?

    @unsubscribe_token = @member.generate_token_for(:club_unsubscribe)
    log_recipient @member.user
    mail to: @member.email, subject: "✏️ #{@club.title}: #{@issue.title} is open for answers"
  end

  def deliver_issue(member, issue)
    @member = member
    @issue = issue
    @club = issue.club
    return unless deliverable?

    @answers = @issue.enabled_answers.where(member: @club.visible_members(@member))
    @unsubscribe_token = @member.generate_token_for(:club_unsubscribe)
    log_recipient @member.user
    mail to: @member.email, subject: "📬 #{@club.title}: #{@issue.title}"
  end

  private

  # The job can run after the club was paused or the member left or never accepted.
  def deliverable?
    @club.active? && @member.active? && @member.club_id == @club.id
  end

  # A reminder waits in the queue. Skip it if the member answered in the meantime.
  def still_unanswered?
    @issue.in_progress? && !@issue.answered_by?(@member)
  end
end
