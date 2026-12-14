# Stores a photo the moment a member picks it on the answer form, on their draft for
# that question (AnswerDraft), so Save doesn't wait on uploads. Removes draft photos.
class AnswerPhotosController < ApplicationController
  include AnswerDraftAccess
  throttle only: :create, to: 300, within: 1.hour, per: :user

  def create
    issue_question = @issue.issue_questions.find(params.require(:question_id))
    return render_draft_error(too_many_message) if full?(issue_question)

    blob = AnswerPhoto.store!(params[:photo], member: @member)
    draft = AnswerDraft.claim!(member: @member, issue_question: issue_question)
    draft.images.attach(blob)
    attachment = draft.images_attachments.find_by!(blob: blob)
    render json: { id: attachment.id, blob_id: blob.id, url: url_for(Answer.display_image(attachment, :thumb)), drafts: draft_question_ids }, status: :created
  rescue AnswerPhoto::Invalid => error
    render_draft_error(error.message)
  rescue AnswerPhoto::UploadFailed => error
    render_draft_error(error.message, status: :service_unavailable)
  end

  def destroy
    attachment = ActiveStorage::Attachment.find_by!(id: params[:id], name: "images", record_type: "AnswerDraft",
                                                    record_id: AnswerDraft.for(@member, @issue).select(:id))
    draft = attachment.record
    attachment.purge_later
    draft.reload.keep_or_drop!
    render json: { drafts: draft_question_ids }
  end

  private

  def full?(issue_question)
    draft = AnswerDraft.find_by(member: @member, issue_question: issue_question)
    answer = Answer.find_by(member: @member, issue_question: issue_question)
    kept = answer ? answer.images_attachments.where.not(id: draft&.removed_image_ids || []).count : 0
    kept + (draft ? draft.images.count : 0) >= Answer::MAX_IMAGES
  end

  def too_many_message
    "You have #{Answer::MAX_IMAGES} photos, the most for one issue. Remove one to add another."
  end
end
