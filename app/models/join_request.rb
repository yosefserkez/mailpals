# Someone with a club's invite link and no session asks to join. They become a pending
# member, and one email lets them in: a new person sets a password and is in the club
# (User#accept_join_requests!), someone with an account signs in and accepts.
#
# Who has an account, and who is already in the club, never shows in the answer.
class JoinRequest
  DISPOSABLE = "Please use your everyday email address. Throwaway inboxes can't start or join clubs."

  attr_reader :club, :name, :email, :error

  def initialize(club:, name:, email:, signup_source:)
    @club = club
    @name = name.to_s.strip
    @email = email.to_s.strip.downcase
    @signup_source = signup_source
  end

  # False when the person has to change something; #error says what.
  def save
    return refuse("Tell us your name, so the club knows who's joining.") if name.blank?
    return refuse(DISPOSABLE) if DisposableEmail.match?(email)

    user = User.find_or_initialize_by(email: email) do |new_user|
      new_user.assign_attributes(name: name, password: SecureRandom.base58, **@signup_source.to_user)
    end
    return refuse(user.errors.full_messages.to_sentence) if user.new_record? && user.invalid?

    member = club.membership(user) if user.persisted?
    return true if member&.active?
    return resend(member) if member

    member = club.members.build(user: user, display_name: user.name.presence || name)
    return refuse(member.errors.full_messages.to_sentence) if member.invalid?

    Member.transaction do
      user.save! if user.new_record?
      member.save!
    end
    send_email(member)
  end

  private

  def refuse(message)
    @error = message
    false
  end

  # One email per InviteLimits::RESEND_COOLDOWN, and none for an invitation we're holding.
  def resend(member)
    return true if member.invitation_held_at || member.invitation_sent_at&.after?(InviteLimits::RESEND_COOLDOWN.ago)

    send_email(member)
  end

  def send_email(member)
    UserMailer.with(member: member, club: club, inviter: club.owner).join_link.deliver_later
    member.update_column(:invitation_sent_at, Time.current)
    true
  end
end
