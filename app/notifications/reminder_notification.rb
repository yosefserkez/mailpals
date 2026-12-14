# Questions are open, or it's the last day to answer. Members we can reach by push get
# the paced answer nudges instead (NudgePlanner), so there's no push here.
class ReminderNotification < Notification
  def initialize(member, issue, final: false)
    @member = member
    @issue = issue
    @final = final
  end

  def user
    @member.user
  end

  def email
    IssueMailer.reply_reminder(@member, @issue, final: @final)
  end
end
