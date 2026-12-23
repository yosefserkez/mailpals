class IssueMailer < ApplicationMailer
  helper IssuesHelper
  helper LettersHelper

  # A reminder waits in the queue, so the last check is here, as it's built: nothing goes
  # to a member who answered, or sat this one out, in the meantime.
  def reply_reminder(member, issue, final: false)
    @member = member
    @issue = issue
    @club = issue.club
    return unless deliverable? && @issue.waiting_for_reply?(@member)

    log_recipient @member.user
    @final = final
    @sections = @issue.sections_questions_answers(@member)
    @answered_names = answered_names
    token = AnswerLink.token_for(@member, @issue)
    @answer_url = answer_link_url(token: token)
    @skip_url = skip_link_url(token: token)
    @unsubscribe_token = @member.generate_token_for(:club_unsubscribe)
    hook = final ? "#{@club.title}: goes out tomorrow" : "#{@club.title}: new questions are open"
    mail to: @member.email, from: club_from(@club), subject: hook
  end

  def deliver_issue(member, issue)
    @member = member
    @issue = issue
    @club = issue.club
    return unless deliverable?

    log_recipient @member.user
    @answers = @issue.enabled_answers.where(member: @club.visible_members(@member))
    @unsubscribe_token = @member.generate_token_for(:club_unsubscribe)
    @records = @club.show_stats? ? Scrapbook.new(@club, @member).records : []
    set_summary
    set_next_issue
    mail to: @member.email, from: club_from(@club), subject: newsletter_subject
  end

  private

  # The next issue's questions end the newsletter. When it is already open (the default
  # schedule opens it at this delivery), its answer link follows them. A member who already
  # sits it out hears nothing about it.
  def set_next_issue
    @next_issue = @club.issues.unsent.where.not(id: @issue.id).order(:deliver_at).first
    return @next_issue = nil if @next_issue.nil? || @next_issue.sat_out_by?(@member)

    @next_sections = @next_issue.sections_questions_answers(@member)
    @next_opens_on = @next_issue.open_at.in_time_zone(@member.time_zone).strftime("%A, %B %-d")
    return if @next_issue.upcoming?

    @next_answer_url = answer_link_url(token: AnswerLink.token_for(@member, @next_issue))
  end

  # "Book Club #12: What made you laugh this week?": the club, the issue's number, then
  # its first question, so each newsletter reads as its own in a pile of them. The inbox
  # preview is who wrote in (set_summary). A custom title stands in for the number.
  def newsletter_subject
    return "#{@club.title}: here's what everyone wrote" if @club.one_off?

    number = @issue.title[/\A\s*Issue\s+(#\d+)\s*\z/i, 1]
    name = number ? "#{@club.title} #{number}" : "#{@club.title}: #{@issue.title}"
    prompt = @issue.issue_questions.where(section: "questions").order(:id).first&.prompt.to_s.squish
    prompt.present? ? "#{name}: #{prompt.truncate(80, separator: " ")}" : name
  end

  # The newsletter's first line and the inbox preview: who's in it, and how many photos.
  def set_summary
    answered = @answers.answered
    @contributors = answered.includes(:member).map { it.member.display_name }.uniq
    @photo_count = ActiveStorage::Attachment.where(record_type: "Answer", record_id: answered.select(:id), name: "images").count
  end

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
