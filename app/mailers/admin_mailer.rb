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
end
