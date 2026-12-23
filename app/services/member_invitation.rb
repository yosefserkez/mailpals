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
      new_user.signup_source = SignupSource::INVITATION
    end
    member = @club.members.build(user: user, role: role, display_name: display_name.presence,
                                 invited_by: @inviter, activated_at: nil)
    return member unless valid?(member, user)

    hold_invites! if !@inviter.invites_held? && InviteLimits.hold?(@inviter)
    member.invitation_held_at = Time.current if @inviter.invites_held?

    Member.transaction do
      user.save! if user.new_record?
      member.save!
      @inviter.events.create!(action: InviteLimits::INVITE_EVENT)
    end
    self.class.send_email(member, inviter: @inviter) unless member.invitation_held_at
    InviteAbuseMonitor.track(member)
    member
  end

  # Sends the invitations an admin let through (Admin::InviteHoldsController).
  def self.release_held(user)
    user.update!(invites_held_at: nil, invites_released_at: Time.current)
    Member.pending.where(invited_by: user).where.not(invitation_held_at: nil).includes(:club).find_each do |member|
      member.update_column(:invitation_held_at, nil)
      send_email(member, inviter: user)
    end
  end

  private

  # Most of this person's invitations go unanswered (InviteLimits.hold?): keep the new
  # ones until an admin has looked, and tell the admin.
  def hold_invites!
    @inviter.update_column(:invites_held_at, Time.current)
    AdminMailer.invites_held(@inviter).deliver_later
  end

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
