# Tunable limits for member invitations. Member validations, MembersController and
# InviteAbuseMonitor read them from here.
module InviteLimits
  # Pending (not yet accepted) members one club can have at a time.
  MAX_PENDING_PER_CLUB = 25

  # Everyone in a club, accepted and pending, the owner included. An admin can raise it
  # for one club (clubs.member_limit). Clubs already past it keep their members.
  MAX_MEMBERS_PER_CLUB = 25

  # Until a user has a proven club (Club#proven?), their pending invitations across all
  # their clubs stay under this.
  MAX_PENDING_UNPROVEN = 25

  # Hold a user's invitations for an admin to look at when people mostly ignore them: at
  # least HOLD_MIN_INVITES invitations at least HOLD_AFTER old, fewer than
  # HOLD_MIN_ACCEPTED of them accepted.
  HOLD_MIN_INVITES = 15
  HOLD_AFTER = 7.days
  HOLD_MIN_ACCEPTED = 0.2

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

  # True when the user's invitations so far look ignored (see HOLD_*). Only invitations
  # sent since an admin last released the user count.
  def self.hold?(user)
    invites = Member.where(invited_by: user).where(created_at: ..HOLD_AFTER.ago)
    invites = invites.where(created_at: user.invites_released_at..) if user.invites_released_at
    total = invites.count
    return false if total < HOLD_MIN_INVITES

    invites.active.count < total * HOLD_MIN_ACCEPTED
  end

  def self.max_per_inviter(user)
    new_account?(user) ? MAX_PER_NEW_INVITER : MAX_PER_ESTABLISHED_INVITER
  end

  def self.new_account?(user)
    user.created_at.nil? || user.created_at > NEW_ACCOUNT_AGE.ago
  end
end
