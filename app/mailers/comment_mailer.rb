class CommentMailer < ApplicationMailer
  def new_comment_notification(comment)
    @comment = comment
    @answer = comment.answer
    @author = @answer.member
    @commenter = comment.member

    return if @author == @commenter

    log_recipient @author.user
    mail(
      to: @author.user.email,
      subject: "💬 #{@answer.issue.club.title}: new comment on your answer"
    )
  end
end
