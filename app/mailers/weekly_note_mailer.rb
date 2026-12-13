# The Sunday note: one email a week across all of a member's clubs (WeeklyNote).
class WeeklyNoteMailer < ApplicationMailer
  def weekly_note(user)
    @user = user
    @note = WeeklyNote.new(user)
    return unless @note.worth_sending?

    log_recipient user
    @zone = @note.zone
    @answer_urls = (@note.this_week + @note.still_open).reject { |entry| entry.answered || entry.opens_later }
                                                       .to_h { |entry| [ entry.issue.id, answer_link_url(token: AnswerLink.token_for(entry.member, entry.issue)) ] }
    @button_url = @answer_urls[@note.first_waiting.issue.id]
    # No click or handoff token: mail apps POST here on their own (RFC 8058).
    @unsubscribe_url = weekly_note_unsubscribe_url(user.generate_token_for(:weekly_note_unsubscribe), e: nil, h: nil)

    # Resend forwards only this headers: hash to the recipient.
    mail to: user.email, subject: "🗓️ Your week in MailPals", headers: {
      "List-Unsubscribe" => "<#{@unsubscribe_url}>",
      "List-Unsubscribe-Post" => "List-Unsubscribe=One-Click"
    }
  end
end
