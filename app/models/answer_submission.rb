# Saves one member's answers to one issue from the answer form. The signed-in reply page
# and the no-sign-in answer link both save through here, so the two paths can't drift.
#
# The question comes only from each answer's key, looked up inside the issue. Answer
# attributes come from a short allowlist, so a crafted body can't move an answer onto
# another question.
class AnswerSubmission
  attr_reader :member, :issue, :answers

  def self.from_params(params, member:, issue:)
    new(
      member: member,
      issue: issue,
      answers_params: params.permit(answers: [ :content, images: [] ]).require(:answers),
      photo_ids_to_delete: params.permit(photo_ids_to_delete: [])[:photo_ids_to_delete].to_a
    )
  end

  def initialize(member:, issue:, answers_params:, photo_ids_to_delete: [])
    @member = member
    @issue = issue
    @answers_params = answers_params
    @photo_ids_to_delete = photo_ids_to_delete
    @answers = []
  end

  # Raises ActiveRecord::RecordInvalid (with the failing answer as its record) on bad input,
  # and ActiveRecord::RecordNotFound when a key names a question outside the issue.
  def save!
    Answer.transaction do
      @answers = @answers_params.to_h.map do |question_id, data|
        answer = Answer.find_or_initialize_by(issue_question: issue.issue_questions.find(question_id), member: member)
        answer.update!(data.slice(:content))
        if data[:images].present? && !answer.images.attach(data[:images])
          raise ActiveRecord::RecordInvalid, answer
        end
        answer
      end
      purge_own_photos if @photo_ids_to_delete.any?
    end
    true
  end

  private

  # Purge only images on this member's own answers to this issue.
  def purge_own_photos
    ActiveStorage::Attachment.where(
      id: @photo_ids_to_delete,
      name: "images",
      record_type: "Answer",
      record_id: issue.answers.where(member: member).select(:id)
    ).find_each(&:purge)
  end
end
