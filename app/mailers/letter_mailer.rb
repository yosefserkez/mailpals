# A group letter (GroupLetter). `letter` goes to a stranger, the person it's for, and
# `to_pass_on` is the owner's copy, made to be forwarded. So neither links into the club
# or carries a click, handoff, answer or leave token. HonoreeLetter decides which one goes.
class LetterMailer < ApplicationMailer
  helper LettersHelper

  def letter(issue)
    set_letter(issue)
    mail to: @club.honoree_email, from: from_name("#{@owner_first_name} and friends"),
         reply_to: email_address_with_name(@letter.owner.email, plain(@owner_name)),
         subject: "#{letter_title} from #{@owner_first_name} and friends"
  end

  def to_pass_on(owner, issue, reason)
    set_letter(issue)
    @reason = reason
    log_recipient owner.user
    mail to: owner.email, from: club_from(@club), subject: "#{letter_title}, to pass on"
  end

  def nobody_wrote(owner, issue)
    @club = issue.club
    @issue = issue
    @honoree_name = plain(@club.honoree_name)
    @unsubscribe_token = owner.generate_token_for(:club_unsubscribe)
    log_recipient owner.user
    mail to: owner.email, from: club_from(@club), subject: "#{letter_title}: nobody wrote in"
  end

  def url_options
    super.except(:e, :h)
  end

  private

  def set_letter(issue)
    @issue = issue
    @club = issue.club
    @letter = HonoreeLetter.new(issue)
    @honoree_name = plain(@club.honoree_name)
    @owner_name = owner_name
    @owner_first_name = @owner_name.split.first
    @sections = issue.sections_questions_answers(nil, @letter.writers)
    @writer_names = @letter.writers.map { |writer| writer.display_name.presence || "A friend" }
    @photo_count = @sections.flat_map { |section| section[:questions] }.sum { |qa| qa[:answers].sum { |answer| answer.images.size } }
  end

  def letter_title
    "A letter for #{@honoree_name}"
  end

  # An old name can hold a link (SafeTextValidator checks only changes).
  def owner_name
    name = plain(@letter.owner&.display_name)
    name.blank? || SafeTextValidator.unsafe?(name) ? "Someone" : name
  end
end
