# Invites a person to a club by email. The invitee starts pending (activated_at: nil),
# gets one invitation email, and must accept before they see club content.
# Member validations enforce the limits in InviteLimits.
class MemberInvitation
  def self.create(club:, inviter:, email:, display_name:, role:)
    new(club: club, inviter: inviter).create(email: email, display_name: display_name, role: role)
  end

  # Emails the invitation and records when it went out.
  def self.send_email(member, inviter:)
    UserMailer.with(inviter: member.club.membership(inviter), member: member, club: member.club).invitation_instructions.deliver_later
    member.update_column(:invitation_sent_at, Time.current)
  end

  def initialize(club:, inviter:)
    @club = club
    @inviter = inviter
  end

  # Returns the member. Check member.persisted? and member.errors.
  def create(email:, display_name:, role:)
    user = User.find_or_initialize_by(email: email.to_s.strip.downcase) do |new_user|
      new_user.name = display_name.presence
      new_user.password = SecureRandom.base58
    end
    member = @club.members.build(user: user, role: role, display_name: display_name.presence,
                                 invited_by: @inviter, activated_at: nil)
    return member unless valid?(member, user)

    Member.transaction do
      user.save! if user.new_record?
      member.save!
      @inviter.events.create!(action: InviteLimits::INVITE_EVENT)
    end
    self.class.send_email(member, inviter: @inviter)
    InviteAbuseMonitor.track(member)
    member
  end

  private

  # Validates the member and a new invitee together, so the form shows every error.
  def valid?(member, user)
    member.validate
    if user.new_record? && user.invalid?
      user.errors.each do |error|
        attribute = error.attribute == :name ? :display_name : :user_email
        member.errors.add(attribute, error.message)
      end
      member.errors.uniq!
    end
    member.errors.empty?
  end
end
