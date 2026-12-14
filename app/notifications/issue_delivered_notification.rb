# The newsletter went out. Email is the product, so everyone gets it by email, and
# members with push on get a push as well.
class IssueDeliveredNotification < Notification
  self.policy = :both

  def initialize(member, issue)
    @member = member
    @issue = issue
  end

  def user
    @member.user
  end

  def email
    IssueMailer.deliver_issue(@member, @issue)
  end

  def push
    PushNotification.issue_delivered(@member, @issue)
  end
end
