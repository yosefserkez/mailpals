# Watches invitation volume. When one inviter or one club goes over
# InviteLimits::ALERT_THRESHOLD invites in InviteLimits::ALERT_WINDOW, it logs a warning
# and emails the admin. It alerts once per inviter or club per window (flag in Rails.cache).
class InviteAbuseMonitor
  def self.track(member)
    new(member).track
  end

  def initialize(member)
    @member = member
  end

  def track
    check("User", @member.invited_by_id, recent.where(invited_by_id: @member.invited_by_id)) if @member.invited_by_id
    check("Club", @member.club_id, recent.where(club_id: @member.club_id).where.not(invited_by_id: nil))
  end

  private

  def recent
    Member.where(created_at: InviteLimits::ALERT_WINDOW.ago..)
  end

  def check(subject_type, subject_id, scope)
    count = scope.count
    return if count <= InviteLimits::ALERT_THRESHOLD

    details = {
      inviter_id: @member.invited_by_id,
      inviter_email: @member.invited_by&.email,
      inviter_created_at: @member.invited_by&.created_at,
      club_id: @member.club_id,
      club_title: @member.club.title,
      ip_address: Current.ip_address
    }
    Rails.logger.warn("[invite_abuse] #{subject_type} ##{subject_id} sent #{count} invites in the last hour #{details.to_json}")

    first_alert = Rails.cache.write("invite_abuse_alert:#{subject_type}:#{subject_id}", true,
                                    expires_in: InviteLimits::ALERT_WINDOW, unless_exist: true)
    return unless first_alert

    AdminMailer.invite_abuse_alert(subject_type: subject_type, subject_id: subject_id, count: count, details: details).deliver_later
  end
end
