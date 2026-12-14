# Nobody answered an issue, so it didn't go out ("crickets", then "last call").
class QuietIssueNotification < Notification
  def initialize(member, issue, next_issue, issues_left)
    @member = member
    @issue = issue
    @next_issue = next_issue
    @issues_left = issues_left
  end

  def user
    @member.user
  end

  def deliverable?
    Member.exists?(id: @member.id) && @member.active?
  end

  def email
    ClubActivityMailer.quiet_issue(@member, @issue, @next_issue, @issues_left)
  end

  def push
    PushNotification.quiet_issue(@member, @issue, @issues_left)
  end
end
