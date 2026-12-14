class AnswersController < ApplicationController
  layout "issue"
  before_action :set_current
  before_action :refuse_sent_issue, only: %i[ new edit create destroy ]

  def index
    redirect_to club_issues_url(@club)
  end

  def show; end

  def new
    @sqa = @issue.sections_questions_answers(@member)
  end

  def edit
    @sqa = @issue.sections_questions_answers(@member)
  end

  def create
    submission = AnswerSubmission.from_params(params, member: @member, issue: @issue)
    submission.save!
    record_push_answer
    redirect_to club_issues_url(@club), notice: "Answers saved.", flash: { confetti: true }
  rescue ActiveRecord::RecordInvalid
    @submission = submission
    flash.now[:alert] = "Your answers weren't saved. Fix the one marked below and save again."
    @sqa = @issue.sections_questions_answers(@member)
    render :new, status: :unprocessable_entity
  end

  def destroy
    @issue.answers.where(member: @member).destroy_all
    redirect_to answers_url, notice: "Answer deleted."
  end

  private

  # Answers to a sent issue are final.
  def refuse_sent_issue
    return unless @issue.sent?

    redirect_to club_issue_path(@club, @issue), alert: "This issue already went out, so its answers are final."
  end

  # Answers saved after a tap on the reminder nudge (see ApplicationController#record_push_tap).
  def record_push_answer
    return unless session[:push_reminder_issue_id] == @issue.id

    session.delete(:push_reminder_issue_id)
    AnalyticsEvent.record("push_answer_saved", member: @member, issue: @issue)
  end

  def set_current
    @club = Club.find(params[:club_id])
    authorize! @club, to: :show?
    @member = @club.membership(current_user)
    @issue = @club.issues.find(params[:issue_id])
    @answer = @issue.answers.find(params[:id]) if params[:id].present?
  end
end
