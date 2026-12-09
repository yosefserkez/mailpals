class Answer < ApplicationRecord
  IMAGE_CONTENT_TYPES = %w[image/jpeg image/png image/webp image/gif image/heic image/heif].freeze
  MAX_IMAGE_SIZE = 10.megabytes
  MAX_IMAGES = 10

  belongs_to :member
  belongs_to :issue_question

  has_many :comments, dependent: :destroy
  has_many_attached :images, dependent: :destroy

  validates :member_id, presence: true
  validates :issue_question_id, presence: true
  validates :member_id, uniqueness: { scope: :issue_question_id }
  validate :no_updates_after_delivery, on: :update
  # Check only on new uploads, so a legacy image doesn't block edits to the answer text.
  validate :acceptable_images, if: -> { attachment_changes.key?("images") }

  scope :by_question, ->(question) { where(issue_question: question) }
  scope :by_member, ->(member) { where(member: member) }
  # Answers with words or a picture. SQL twin of !unanswered?: the form saves a row for
  # every question, blank ones included, so a row alone is not an answer.
  scope :answered, -> {
    # SQLite TRIM strips only spaces by default. Strip tabs and newlines too, like blank?.
    where("TRIM(COALESCE(answers.content, ''), ' ' || char(9) || char(10) || char(13)) <> ''")
      .or(where(id: ActiveStorage::Attachment.where(record_type: "Answer", name: "images").select(:record_id)))
  }

  def unanswered?
    content.blank? && images.empty?
  end

  def self.member_answers(member)
    where(member: member)
  end

  def club
    issue_question.club
  end

  def issue
    issue_question.issue
  end

  private

  def acceptable_images
    errors.add(:images, "can't be more than #{MAX_IMAGES} per answer") if images.size > MAX_IMAGES
    if images.any? { |image| !image.content_type.in?(IMAGE_CONTENT_TYPES) }
      errors.add(:images, "must be JPEG, PNG, WebP, GIF or HEIC files")
    end
    if images.any? { |image| image.byte_size > MAX_IMAGE_SIZE }
      errors.add(:images, "must be #{MAX_IMAGE_SIZE / 1.megabyte} MB or smaller each")
    end
  end

  def no_updates_after_delivery
    if issue_question.issue.sent?
      errors.add(:base, "This issue already went out, so you can't change your answer.")
    end
  end
end
