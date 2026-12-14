# Autosaves the answer form as a draft (AnswerDraft), and throws drafts away.
class AnswerDraftsController < ApplicationController
  include AnswerDraftAccess
  throttle only: :update, to: 1_000, within: 1.hour, per: :user

  def update
    AnswerDraft.record!(
      member: @member,
      issue: @issue,
      answers_params: params.permit(answers: [ :content, { order: [], captions: {} } ]).fetch(:answers, {}),
      photo_ids_to_delete: params.permit(photo_ids_to_delete: [])[:photo_ids_to_delete].to_a
    )
    render json: { drafts: draft_question_ids }
  end

  # One question's draft with question_id, else every draft on this issue.
  def destroy
    drafts = AnswerDraft.for(@member, @issue)
    drafts = drafts.where(issue_question_id: params[:question_id]) if params[:question_id].present?
    drafts.destroy_all
    render json: { drafts: draft_question_ids }
  end
end
