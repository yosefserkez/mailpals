class AdminMailer < ApplicationMailer
  # Sent by InviteAbuseMonitor when one inviter or one club sends many invitations.
  def invite_abuse_alert(subject_type:, subject_id:, count:, details:)
    @subject_type = subject_type
    @subject_id = subject_id
    @count = count
    @details = details
    return if User.admin_emails.empty?

    mail to: User.admin_emails,
         subject: "[Mailpals] Invite abuse alert: #{subject_type} ##{subject_id} sent #{count} invites in 1 hour"
  end

  # Sent by AdminAlert: something on the platform needs a look, such as a mail provider
  # that refuses to send.
  def alert(subject:, body:, url: nil)
    @body = body
    @url = url
    return if User.admin_emails.empty?

    mail to: User.admin_emails, subject: "[Mailpals] #{subject}"
  end

  # Sent by MemberInvitation when InviteLimits.hold? puts a user's invitations on hold.
  def invites_held(user)
    @user = user
    sent = Member.where(invited_by: user)
    @sent = sent.count
    @joined = sent.active.count
    return if User.admin_emails.empty?

    mail to: User.admin_emails, subject: "[Mailpals] Invitations on hold: #{user.email}"
  end
end
