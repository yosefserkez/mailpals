# Someone commented on your answer.
class CommentNotification < Notification
  def initialize(comment)
    @comment = comment
    @author = comment.answer.member
  end

  def user
    @author.user
  end

  # Same rules as CommentMailer: not your own comment, and only while you're an active
  # member of an active club.
  def deliverable?
    @author.present? && @comment.member != @author && @author.active? && @author.club.active?
  end

  def email
    CommentMailer.new_comment_notification(@comment)
  end

  def push
    PushNotification.new_comment(@comment)
  end
end
