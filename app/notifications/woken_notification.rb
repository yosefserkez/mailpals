# Someone woke the club up. Sent to the people who run it.
class WokenNotification < Notification
  def initialize(member, waker)
    @member = member
    @waker = waker
  end

  def user
    @member.user
  end

  def deliverable?
    Member.exists?(id: @member.id) && @member.active? && @member.club.active?
  end

  def email
    ClubActivityMailer.woken(@member, @waker)
  end

  def push
    PushNotification.woken(@member, @waker)
  end
end
