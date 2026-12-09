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
          render turbo_stream: [
            turbo_stream.prepend("comments-#{@answer.id}", partial: "comments/comment", locals: { comment: @comment }),
            turbo_stream.update("comment-count-#{@answer.id}", @answer.comments.count)
          ]
        end
        format.html { redirect_to [ @answer.club, @answer.issue, @answer ], notice: "Comment posted." }
      else
        format.turbo_stream do
          render turbo_stream: turbo_stream.update("new_comment_form_#{@answer.id}", partial: "form", locals: { comment: @comment })
        end
        format.html { render :new, status: :unprocessable_entity }
      end
    end
  end

  private
    # Only allow a list of trusted parameters through.
    def comment_params
      params.expect(comment: [ :content ])
    end
end
