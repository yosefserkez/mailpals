class IssueMailer < ApplicationMailer
  helper IssuesHelper

  def reply_reminder(member, issue, final: false)
    @member = member
    @issue = issue
    @club = issue.club
    return unless deliverable?

    @final = final
    @sections = @issue.sections_questions_answers(@member)
    @answered_names = answered_names
    @answer_url = answer_link_url(token: AnswerLink.token_for(@member, @issue))
    @unsubscribe_token = @member.generate_token_for(:club_unsubscribe)
    log_recipient @member.user
    hook = final ? "⏰ #{@club.title}: last day to answer" : "✏️ #{@club.title}: new questions are open"
    mail to: @member.email, subject: hook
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

  # Who already answered, as the recipient can see them. Names only, never a count.
  def answered_names
    ids = @issue.answered_member_ids
    @club.visible_members(@member)
         .select { |m| m.active? && m.id != @member.id && ids.include?(m.id) }
         .map(&:display_name)
  end

  # The job can run after the club was paused or the member left or never accepted.
  def deliverable?
    @club.active? && @member.active? && @member.club_id == @club.id
  end
end
