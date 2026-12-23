# The letter itself, to the person a group letter is for (GroupLetter). They're a stranger
# at an address someone typed in, so this is the one place that decides whether we mail
# them, and it mails them once, ever (clubs.honoree_sent_at).
#
# Everything everyone wrote goes in, whoever hid whom: the group is told so where they write.
# When the letter can't go, the owner gets a copy to forward (LetterNotSentNotification).
class HonoreeLetter
  # Two people have to mean it: one account can't use this to write to anyone.
  MIN_WRITERS = 2
  # Letters one address gets from all groups together. Deleting a club doesn't reset it:
  # the count comes from the sent email log.
  MAX_PER_ADDRESS = 3
  ADDRESS_WINDOW = 30.days

  attr_reader :issue, :club

  def initialize(issue)
    @issue = issue
    @club = issue.club
  end

  # Active members who wrote something real.
  def writers
    @writers ||= club.members.active.where(id: issue.answered_member_ids).order(:id).to_a
  end

  def owner
    @owner ||= club.members.active.find_by(role: :owner)
  end

  # Why we don't mail the honoree, or nil when we do.
  def obstacle
    if writers.empty? then :nobody_wrote
    elsif club.honoree_email.blank? then :no_address
    elsif writers.size < MIN_WRITERS then :too_few_writers
    elsif blocked? then :blocked
    end
  end

  def sent?
    club.honoree_sent_at.present?
  end

  # Safe to call again after a failure. The claim comes right before the send. If every
  # provider refused, nothing went out, so the claim is given back for the retry. After any
  # other error the letter may be out, so it stays claimed.
  def deliver
    club.reload
    return if sent? || club.inactive?

    if (reason = obstacle)
      Notifier.deliver_later(LetterNotSentNotification, owner, issue, reason.to_s) if owner
      return
    end

    letter = LetterMailer.letter(issue)
    letter.message # Render first: a broken template must not use up the claim.
    return unless claim

    begin
      letter.deliver_now
    rescue MailProviders::AllRefused
      club.update_columns(honoree_sent_at: nil)
      raise
    end
  end

  private

  def claim
    Club.where(id: club.id, honoree_sent_at: nil).update_all(honoree_sent_at: Time.current) == 1
  end

  # Replies go to the owner, so the owner's address has to be theirs.
  def blocked?
    owner.nil? || !owner.user.verified? || club.honoree_a_member? || address_had_enough?
  end

  def address_had_enough?
    letters = SentEmail.where(mailer: "LetterMailer", action: "letter", to: club.honoree_email)
    letters.where.not(complained_at: nil).exists? || letters.where(created_at: ADDRESS_WINDOW.ago..).count >= MAX_PER_ADDRESS
  end
end
