class AnswersController < ApplicationController
  layout "issue"
  before_action :set_current

  def index
    redirect_to club_issues_url(@club)
  end

  def show; end

  def new
    @sqa = @issue.sections_questions_answers(@member)
  end

  def edit
    flash.now[:alert] = "This issue email has already been sent. Any updates will only be reflected on the Mailpals website." if @issue.sent?
    @sqa = @issue.sections_questions_answers(@member)
  end

  def create
    begin
      Answer.transaction do
        @answers = answer_params.to_h.map do |id, answer_data|
          answer = Answer.find_or_initialize_by(
            issue_question: @issue.issue_questions.find(id),
            member: @member,
          )
          answer.update!(
            answer_data.except(:images)
          )
          if answer_data[:images].present? && !answer.images.attach(answer_data[:images])
            raise ActiveRecord::RecordInvalid, answer
          end
        end
        purge_own_photos(photo_ids_to_delete) if photo_ids_to_delete.any?
      end
      redirect_to club_issues_url(@club), notice: "Answers were successfully created.", flash: { confetti: true }
    rescue ActiveRecord::RecordInvalid => exception
      flash.now[:alert] = exception.record.errors.full_messages.join("<br/>")
      @sqa = @issue.sections_questions_answers(@member)
      render :new, status: :unprocessable_entity
    end
  end

  def destroy
    @issue.answers.where(member: @member).destroy_all
    redirect_to answers_url, notice: "Answer was successfully destroyed."
  end

  private

  def set_current
    @club = Club.find(params[:club_id])
    authorize! @club, to: :show?
    @member = @club.membership(current_user)
    @issue = @club.issues.find(params[:issue_id])
    @answer = @issue.answers.find(params[:id]) if params[:id].present?
  end

  # The form sends attachment IDs. Purge only images on the current member's own answers to this issue.
  def purge_own_photos(ids)
    ActiveStorage::Attachment.where(
      id: ids,
      name: "images",
      record_type: "Answer",
      record_id: @issue.answers.where(member: @member).select(:id)
    ).find_each(&:purge)
  end

  def photo_ids_to_delete
    params.permit(photo_ids_to_delete: [])[:photo_ids_to_delete].to_a
  end

  def answer_params
    params.permit(answers: [ :issue_question_id, :content, images: [], photo_ids_to_delete: [] ]).require(:answers)
  end
end
