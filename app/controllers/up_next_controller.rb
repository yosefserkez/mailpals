# Saves one answer from the Up next card on home, then shows the next card. It saves
# through AnswerSubmission, like the answer form, so drafts and photos work the same.
# With Turbo the deck comes back without that card, the one after it on top; without
# JavaScript the form reloads home.
class UpNextController < ApplicationController
  layout "club"

  def create
    @question = IssueQuestion.find(params.require(:question_id))
    authorize! @question, to: :answer?
    @issue = @question.issue
    @member = @issue.club.active_membership(current_user)
    skipped = UpNext.new(current_user, skipped: params[:skip]).skipped

    submission = AnswerSubmission.new(member: @member, issue: @issue, answers_params: answer_params, photo_ids_to_delete: photo_ids_to_delete)
    if nothing_to_save?
      @error = @question.kind == "image" ? "Add a photo, or tap Skip for now." : "Write an answer, or tap Skip for now."
      return render_failure(skipped)
    end

    submission.save!
    record_nudge_answer
    respond_to do |format|
      format.turbo_stream { render_next(skipped) }
      format.html do
        flash[:up_next_saved] = true
        redirect_to clubs_path(skip: skipped.presence)
      end
    end
  rescue ActiveRecord::RecordInvalid => error
    @error = error.record.errors.full_messages.to_sentence
    render_failure(skipped)
  end

  private

  # Saved after a tap on the nudge for this question (ApplicationController#record_nudge_tap).
  def record_nudge_answer
    return unless session[:push_nudge_question_id] == @question.id

    session.delete(:push_nudge_question_id)
    AnalyticsEvent.record("push_answer_saved", member: @member, issue: @issue)
  end

  # Only this card's question, whatever else the request carries.
  def answer_params
    data = params.fetch(:answers, {}).permit(@question.id.to_s => [ :content, { images: [], order: [], captions: {} } ])
    { @question.id.to_s => data.fetch(@question.id.to_s, {}) }
  end

  def photo_ids_to_delete
    params.permit(photo_ids_to_delete: [])[:photo_ids_to_delete].to_a
  end

  # Save and next with nothing typed or picked would leave the card where it is.
  def nothing_to_save?
    data = answer_params[@question.id.to_s]
    return false if data[:content].present? && data[:content].to_s.strip.present?
    return false if Array(data[:images]).any? { |file| file.respond_to?(:original_filename) }
    return false if AnswerDraft.find_by(member: @member, issue_question: @question)&.images&.attached?

    answer = Answer.find_by(member: @member, issue_question: @question)
    !(answer && answer.images_attachments.where.not(id: photo_ids_to_delete).exists?)
  end

  def render_next(skipped)
    up_next = UpNext.new(current_user, skipped: skipped, after: @question.id)
    render turbo_stream: [
      turbo_stream.replace("up_next", partial: "clubs/up_next", locals: { up_next: up_next, saved: true, focus: true }),
      turbo_stream.replace("clubs-list", partial: "clubs/clubs_list", locals: { clubs_list: ClubsList.new(current_user, up_next) }),
      turbo_stream.replace("app-badge", partial: "shared/app_badge")
    ]
  end

  def render_failure(skipped)
    @up_next = UpNext.new(current_user, skipped: skipped, first: @question.id)
    @failed = { question: @question, content: answer_params.dig(@question.id.to_s, :content), error: @error }
    respond_to do |format|
      format.turbo_stream do
        render turbo_stream: turbo_stream.replace("up_next", partial: "clubs/up_next",
                                                  locals: { up_next: @up_next, focus: true, failed: @failed }),
               status: :unprocessable_entity
      end
      format.html do
        @clubs_list = ClubsList.new(current_user, @up_next)
        render "clubs/index", status: :unprocessable_entity
      end
    end
  end
end
