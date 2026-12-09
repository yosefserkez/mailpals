# Tunable limits for member invitations. Member validations, MembersController and
# InviteAbuseMonitor read them from here.
module InviteLimits
  # Pending (not yet accepted) members one club can have at a time.
  MAX_PENDING_PER_CLUB = 25

  # Invitations one user can send in a rolling window.
  INVITER_WINDOW = 24.hours
  NEW_ACCOUNT_AGE = 7.days
  MAX_PER_NEW_INVITER = 10
  MAX_PER_ESTABLISHED_INVITER = 50
  # Event action recorded for each invitation sent. The per-inviter count reads these.
  INVITE_EVENT = "member_invited"

  # A manager can resend one member's invitation once per cooldown.
  RESEND_COOLDOWN = 1.hour

  # Alert the admin when one inviter or one club sends more than this in the window.
  ALERT_THRESHOLD = 15
  ALERT_WINDOW = 1.hour

  def self.max_per_inviter(user)
    new_account?(user) ? MAX_PER_NEW_INVITER : MAX_PER_ESTABLISHED_INVITER
  end

  def self.new_account?(user)
    user.created_at.nil? || user.created_at > NEW_ACCOUNT_AGE.ago
  end
end
