# Saves one member's answers to one issue from the answer form. The signed-in reply page
# and the no-sign-in answer link both save through here, so the two paths can't drift.
#
# The question comes only from each answer's key, looked up inside the issue. Answer
# attributes come from a short allowlist, so a crafted body can't move an answer onto
# another question.
#
# The form holds the words and which saved photos to remove. Photos picked with
# JavaScript are already stored on the member's draft (AnswerDraft) and move to the
# answer here. Without JavaScript they arrive as files and go to storage before anything
# is saved: Active Storage would otherwise upload after the commit, and a storage failure
# would leave saved photos with no file. A successful save clears the drafts.
class AnswerSubmission
  attr_reader :member, :issue, :answers, :photo_ids_to_delete

  def self.from_params(params, member:, issue:)
    new(
      member: member,
      issue: issue,
      answers_params: params.permit(answers: [ :content, { images: [], order: [], captions: {} } ]).require(:answers),
      photo_ids_to_delete: params.permit(photo_ids_to_delete: [])[:photo_ids_to_delete].to_a
    )
  end

  def initialize(member:, issue:, answers_params:, photo_ids_to_delete: [])
    @member = member
    @issue = issue
    @answers_params = answers_params
    @photo_ids_to_delete = photo_ids_to_delete.compact_blank.map(&:to_s)
    @answers = []
  end

  # Raises ActiveRecord::RecordInvalid (with the failing answer as its record) on bad input
  # or a failed upload, and ActiveRecord::RecordNotFound when a key names a question
  # outside the issue. On either error nothing is saved, drafts stay, and #answers keeps
  # what the member sent so the form can show it again.
  def save!
    entries = build_entries
    entries.each { |entry| check_photos!(entry) }
    entries.each { |entry| upload_photos!(entry) }

    Answer.transaction do
      removed_photos.destroy_all # each file is purged once this commits
      entries.each do |entry|
        answer = entry[:answer]
        answer.images.attach(entry[:blobs]) if entry[:blobs].any?
        answer.save!
        if (draft = entry[:draft])
          draft.hand_over_images_to(answer)
          answer.save!
        end
        answer.photo_captions = captions(answer, entry)
        answer.photo_order = photo_order(answer, entry)
        answer.save! if answer.changed?
      end
    end
    true
  rescue ActiveRecord::RecordInvalid
    discard_uploads(entries)
    raise
  end

  private

  def build_entries
    drafts = AnswerDraft.for(member, issue).includes(images_attachments: :blob).index_by(&:issue_question_id)
    @answers_params.to_h.map do |question_id, data|
      answer = Answer.find_or_initialize_by(issue_question: issue.issue_questions.find(question_id), member: member)
      answer.content = data[:content] if data.key?(:content)
      @answers << answer
      files = Array(data[:images]).select { |file| file.respond_to?(:original_filename) }
      { answer: answer, files: files, draft: drafts[answer.issue_question_id], blobs: [], captions: data[:captions], order: data[:order] }
    end
  end

  # Cheap checks on what the browser claims, so a bad file is refused before it uploads.
  # The model checks the real type and size again once the file is identified.
  def check_photos!(entry)
    answer, files, draft = entry.values_at(:answer, :files, :draft)
    adding = files.size + (draft ? draft.images.size : 0)
    return if adding.zero?

    kept = answer.persisted? ? answer.images_attachments.where.not(id: @photo_ids_to_delete).count : 0
    answer.errors.add(:images, Answer::TOO_MANY_IMAGES) if kept + adding > Answer::MAX_IMAGES
    answer.errors.add(:images, Answer::WRONG_IMAGE_TYPE) if files.any? { |file| !file.content_type.in?(Answer::IMAGE_CONTENT_TYPES) }
    answer.errors.add(:images, Answer::IMAGE_TOO_BIG) if files.any? { |file| file.size > Answer::MAX_IMAGE_SIZE }
    raise ActiveRecord::RecordInvalid, answer if answer.errors.any?
  end

  def upload_photos!(entry)
    entry[:files].each do |file|
      entry[:blobs] << AnswerPhoto.store!(file, member: member)
    end
  rescue AnswerPhoto::Invalid, AnswerPhoto::UploadFailed => error
    entry[:answer].errors.add(:images, error.is_a?(AnswerPhoto::UploadFailed) ? Answer::UPLOAD_FAILED : Answer::WRONG_IMAGE_TYPE)
    raise ActiveRecord::RecordInvalid, entry[:answer]
  end

  # Uploaded here but never attached. The daily job would get them; this is sooner.
  def discard_uploads(entries)
    entries&.each { |entry| entry[:blobs].each(&:purge_later) }
  end

  # The answer's captions after this save: saved ones, then the draft's changes, then what
  # the form sent, for the photos the answer has now. Blank ones go.
  def captions(answer, entry)
    typed = entry[:captions].to_h.to_h { |blob_id, text| [ blob_id.to_s, Answer.clean_caption(text) ] }
    blob_ids = ActiveStorage::Attachment.where(record: answer, name: "images").pluck(:blob_id).map(&:to_s)
    answer.photo_captions.merge(entry[:draft]&.photo_captions || {}).merge(typed).slice(*blob_ids).compact_blank
  end

  # The order the form sent, else the draft's, else the saved one, for the photos the
  # answer has now. Photos it leaves out go after, oldest first (Answer#ordered_images).
  def photo_order(answer, entry)
    order = Array(entry[:order]).compact_blank.presence || entry[:draft]&.photo_order.presence || answer.photo_order
    blob_ids = ActiveStorage::Attachment.where(record: answer, name: "images").pluck(:blob_id).map(&:to_s)
    order.map(&:to_s) & blob_ids
  end

  # Only images on this member's own answers to this issue.
  def removed_photos
    return ActiveStorage::Attachment.none if @photo_ids_to_delete.empty?

    ActiveStorage::Attachment.where(
      id: @photo_ids_to_delete,
      name: "images",
      record_type: "Answer",
      record_id: issue.answers.where(member: member).select(:id)
    )
  end
end
