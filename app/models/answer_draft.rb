# A member's unsaved changes to one answer. The answer form autosaves here as they type,
# pick photos or mark saved photos for removal, so nothing is lost when they leave the
# page. Only saved answers go out in the newsletter; Save turns the draft into the answer
# (AnswerSubmission) and Discard throws it away.
#
# content is nil when the words match the saved answer. Draft photos attach to the draft
# itself and move to the answer on save. photo_captions holds only captions that differ
# from the answer's, keyed by blob id, for draft photos and saved ones alike.
class AnswerDraft < ApplicationRecord
  belongs_to :member
  belongs_to :issue_question

  has_many_attached :images, dependent: :purge_later do |attachable|
    attachable.variant :thumb, resize_to_fill: [ 240, 240 ], preprocessed: true
    # Whole, not cropped: the answer form's row of photos.
    attachable.variant :preview, resize_to_limit: [ 480, 480 ]
  end

  validates :issue_question_id, uniqueness: { scope: :member_id }

  scope :for, ->(member, issue) { where(member: member, issue_question: issue.issue_questions) }
  # Drafts for issues that already went out can never be saved.
  scope :stale, -> { joins(issue_question: :issue).where.not(issues: { sent_at: nil }) }

  # Records what the form holds for these questions. A question whose form matches its
  # saved answer, and that has no draft photos, loses its draft.
  def self.record!(member:, issue:, answers_params:, photo_ids_to_delete:)
    removing = photo_ids_to_delete.compact_blank.map(&:to_s)
    transaction do
      answers_params.to_h.each do |question_id, data|
        issue_question = issue.issue_questions.find(question_id)
        answer = Answer.find_by(member: member, issue_question: issue_question)
        draft = find_or_initialize_by(member: member, issue_question: issue_question)

        typed = normalize(data[:content]) if data.key?(:content)
        draft.content = typed.nil? || typed == normalize(answer&.content) ? nil : typed
        draft.removed_image_ids = answer ? answer.images_attachments.where(id: removing).pluck(:id).map(&:to_s) : []
        draft.photo_captions = caption_changes(data[:captions], answer) if data.key?(:captions)
        draft.photo_order = order_change(data[:order], answer, draft) if data.key?(:order)
        draft.keep_or_drop!
      end
    end
  end

  # The member's draft for a question, made if there is none. The form uploads two photos
  # at once, so two requests can both find none: the one that loses takes the other's row.
  def self.claim!(member:, issue_question:)
    find_or_create_by!(member: member, issue_question: issue_question)
  rescue ActiveRecord::RecordInvalid, ActiveRecord::RecordNotUnique
    find_by!(member: member, issue_question: issue_question)
  end

  # The typed captions that differ from the answer's. A cleared caption stays, as "".
  def self.caption_changes(typed, answer)
    saved = answer&.photo_captions || {}
    typed.to_h.to_h { |blob_id, text| [ blob_id.to_s, Answer.clean_caption(text) ] }
         .reject { |blob_id, text| text == saved[blob_id].to_s }
  end

  # The order the form sent, if it differs from the one the form shows without a draft
  # order: the answer's photos in their order, then the draft's in the order added.
  def self.order_change(typed, answer, draft)
    typed = Array(typed).compact_blank.map(&:to_s)
    unchanged = (answer ? answer.ordered_images.map(&:blob_id) : []) +
                (draft.persisted? ? draft.images_attachments.order(:id).pluck(:blob_id) : [])
    typed == unchanged.map(&:to_s) ? [] : typed
  end

  def self.normalize(text)
    text.to_s.gsub("\r\n", "\n")
  end

  def changes_answer?
    !content.nil? || removed_image_ids.any? || images.attached? || photo_captions.any? || photo_order.any?
  end

  # Captions and order only for photos still on the draft or the answer.
  def keep_or_drop!
    blob_ids = photo_blob_ids
    self.photo_captions = photo_captions.slice(*blob_ids)
    self.photo_order = photo_order.map(&:to_s) & blob_ids
    if changes_answer?
      save!
    elsif persisted?
      destroy!
    end
  end

  def photo_blob_ids
    answer = Answer.find_by(member_id: member_id, issue_question_id: issue_question_id)
    ids = ActiveStorage::Attachment.where(name: "images", record_type: self.class.name, record_id: id).pluck(:blob_id)
    ids += answer.images_attachments.pluck(:blob_id) if answer
    ids.map(&:to_s)
  end

  # On save: the draft's photos join the answer and the draft goes, keeping the files.
  # Plain SQL deletes skip the purge that destroying the draft would start.
  def hand_over_images_to(answer)
    blobs = images.blobs.to_a
    answer.images.attach(blobs) if blobs.any?
    ActiveStorage::Attachment.where(record_type: self.class.name, record_id: id).delete_all
    self.class.where(id: id).delete_all
  end
end
