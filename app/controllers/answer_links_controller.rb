# The no-sign-in answer form, opened from a reminder or issue email. The token (see
# AnswerLink) is the only credential, and it reaches only that member's answers to that
# issue. GET only shows the form: mail scanners open links.
class AnswerLinksController < ApplicationController
  skip_before_action :authenticate
  before_action :resolve_link
  layout "issue"

  def show
    # The redirect after a save lands here too; that save already counted.
    AnalyticsEvent.record("answer_link_opened", member: @member, issue: @issue) unless flash[:confetti]
    @sqa = @issue.sections_questions_answers(@member)
  end

  def create
    submission = AnswerSubmission.from_params(params, member: @member, issue: @issue)
    submission.save!
    AnalyticsEvent.record("answer_link_saved", member: @member, issue: @issue)
    redirect_to answer_link_path(token: params[:token]), notice: "Answers saved.", flash: { confetti: true }
  rescue ActiveRecord::RecordInvalid
    @submission = submission
    flash.now[:alert] = "Your answers weren't saved. Fix the one marked below and save again."
    @sqa = @issue.sections_questions_answers(@member)
    render :show, status: :unprocessable_entity
  end

  private

  def resolve_link
    link = AnswerLink.resolve(params[:token])
    @member = link.member
    @issue = link.issue
    @club = @member&.club
    return if link.valid?

    AnalyticsEvent.record("answer_link_dead", member: @member, issue: @issue)
    @reason = link.reason
    @issue = nil # the layout shows issue breadcrumbs only for a live link
    render :unavailable, status: :unprocessable_entity
  end
end
