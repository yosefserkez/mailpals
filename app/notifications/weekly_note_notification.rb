# The Sunday note (WeeklyNote). Members we can reach by push get the paced answer nudges
# instead (NudgePlanner), so there's no push here.
class WeeklyNoteNotification < Notification
  def initialize(user)
    @user = user
  end

  attr_reader :user

  def email
    WeeklyNoteMailer.weekly_note(@user)
  end
end
