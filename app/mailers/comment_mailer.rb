class CommentMailer < ApplicationMailer
  def new_comment_notification(comment)
    @comment = comment
    @answer = comment.answer
    @author = @answer.member
    @commenter = comment.member

    return if @author == @commenter
    return unless deliverable?

    @unsubscribe_token = @author.generate_token_for(:club_unsubscribe)
    log_recipient @author.user
    mail(
      to: @author.user.email,
      from: club_from(@answer.issue.club),
      subject: "#{@answer.issue.club.title}: #{@commenter.display_name} commented on your answer"
    )
  end

  private

  # The job can run after the club was paused or the author left.
  def deliverable?
    @author.present? && @author.active? && @author.club.active?
  end
end
