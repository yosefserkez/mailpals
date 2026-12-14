class CommentsController < ApplicationController
  throttle only: :create, to: 30, within: 10.minutes, per: :user

  def create
    club = Club.find(params[:club_id])
    authorize! club, to: :show?
    @answer = club.issues.find(params[:issue_id]).answers.find(params[:answer_id])
    @comment = @answer.comments.build(comment_params)
    @comment.member = current_user.membership(@answer.club)

    respond_to do |format|
      if @comment.save
        unless @comment.member == @answer.member
          CommentMailer.new_comment_notification(@comment).deliver_later
          PushNotification.new_comment(@comment).deliver_later
        end
        format.turbo_stream do
          # The thread again, open, so the new reply shows at the end even when it's the first.
          render turbo_stream: turbo_stream.replace("comment-thread-#{@answer.id}", partial: "comments/thread", locals: { answer: @answer, open: true })
        end
        format.html { redirect_to [ @answer.club, @answer.issue, @answer ], notice: "Comment posted." }
      else
        format.turbo_stream do
          render turbo_stream: turbo_stream.replace("new_comment_form_#{@answer.id}", partial: "form", locals: { comment: @comment, answer: @answer })
        end
        # There is no comment page: go back to the answer with its Reply form open.
        format.html do
          redirect_to club_issue_path(@answer.club, @answer.issue, answer: @answer.id, comment_on: @answer.id, anchor: "answer-#{@answer.id}"),
                      alert: @comment.errors.full_messages.to_sentence
        end
      end
    end
  end

  private
    # Only allow a list of trusted parameters through.
    def comment_params
      params.expect(comment: [ :content ])
    end
end
