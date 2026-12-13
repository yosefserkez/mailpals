# Finds the member and issue for the answer form's background requests (draft autosave
# and draft photos). Signed-in members reach them under their issue. The no-sign-in
# answer link reaches them under its token, which covers only that member and issue.
module AnswerDraftAccess
  extend ActiveSupport::Concern

  included do
    skip_before_action :authenticate, if: -> { params[:token].present? }
    before_action :set_member_and_issue
  end

  private

  def set_member_and_issue
    if params[:token].present?
      link = AnswerLink.resolve(params[:token])
      return render_draft_error("This answer link has closed.") unless link.valid?

      @member = link.member
      @issue = link.issue
    else
      club = Club.find(params[:club_id])
      authorize! club, to: :show?
      @member = club.membership(current_user) || raise(ActiveRecord::RecordNotFound)
      @issue = club.issues.find(params[:issue_id])
    end
    render_draft_error("This issue already went out.") if @issue.sent?
  end

  def render_draft_error(message, status: :unprocessable_entity)
    render json: { error: message }, status: status
  end

  # Question ids with a draft, so the form can mark them.
  def draft_question_ids
    AnswerDraft.for(@member, @issue).pluck(:issue_question_id)
  end
end
