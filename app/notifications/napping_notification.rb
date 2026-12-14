# The club paused for inactivity. Anyone can wake it from the link.
class NappingNotification < Notification
  def initialize(member)
    @member = member
  end

  def user
    @member.user
  end

  def deliverable?
    Member.exists?(id: @member.id) && @member.active? && @member.club.paused_for_inactivity?
  end

  def email
    ClubActivityMailer.napping(@member)
  end

  def push
    PushNotification.napping(@member)
  end
end
