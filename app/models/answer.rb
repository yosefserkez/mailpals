class Answer < ApplicationRecord
  IMAGE_CONTENT_TYPES = %w[image/jpeg image/png image/webp image/gif image/heic image/heif].freeze
  MAX_IMAGE_SIZE = 10.megabytes
  MAX_IMAGES = 5
  MAX_CAPTION = 200
  TOO_MANY_IMAGES = "are limited to #{MAX_IMAGES} per issue".freeze
  WRONG_IMAGE_TYPE = "must be JPEG, PNG, WebP, GIF or HEIC files".freeze
  IMAGE_TOO_BIG = "must be #{MAX_IMAGE_SIZE / 1.megabyte} MB or smaller each".freeze
  UPLOAD_FAILED = "didn't upload. Something went wrong. Try again.".freeze

  belongs_to :member
  belongs_to :issue_question

  has_many :comments, dependent: :destroy

  # Links in the words get their title and picture fetched in the background, ready for
  # the issue page and the email (LinkPreview).
  after_commit :request_link_previews, on: %i[create update], if: :saved_change_to_content?
  # Removing a photo purges its file once the save commits. The form and the issue page
  # show resized copies, so nobody downloads a full-size photo to see a thumbnail.
  has_many_attached :images, dependent: :purge_later do |attachable|
    attachable.variant :thumb, resize_to_fill: [ 240, 240 ], preprocessed: true
    # Whole, not cropped: the answer form's row of photos.
    attachable.variant :preview, resize_to_limit: [ 480, 480 ]
    attachable.variant :display, resize_to_limit: [ 1600, 1600 ], preprocessed: true
  end

  # A real answer always wins over "not this time" (IssueSkip). A blank row doesn't.
  after_save :end_sit_out, unless: :unanswered?

  validates :member_id, presence: true
  validates :issue_question_id, presence: true
  validates :member_id, uniqueness: { scope: :issue_question_id }
  validate :no_updates_after_delivery
  validate :captions_fit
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

  # A photo's caption, kept in photo_captions by the photo's blob id so it follows the
  # photo from the draft to the answer.
  def caption_for(attachment)
    photo_captions[attachment.blob_id.to_s].presence
  end

  # The photos in the order the member put them (photo_order, blob ids), then any not in
  # that order, oldest first. The issue page, the email and the archive show this order.
  def ordered_images
    Answer.order_photos(images.to_a, photo_order)
  end

  def self.order_photos(attachments, order)
    position = order.map(&:to_s).each_with_index.to_h
    attachments.sort_by { |attachment| [ position.fetch(attachment.blob_id.to_s, order.size), attachment.id ] }
  end

  # One line, no extra spaces.
  def self.clean_caption(text)
    text.to_s.squish
  end

  def unanswered?
    content.blank? && images.empty?
  end

  # A resized copy when the server can make one, else the original.
  def self.display_image(image, variant = :display)
    image.variable? ? image.variant(variant) : image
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

  def captions_fit
    return unless photo_captions.values.any? { |caption| caption.to_s.length > MAX_CAPTION }

    errors.add(:base, "A photo caption can be up to #{MAX_CAPTION} characters.")
  end

  def acceptable_images
    errors.add(:images, TOO_MANY_IMAGES) if images.size > MAX_IMAGES
    errors.add(:images, WRONG_IMAGE_TYPE) if images.any? { |image| !image.content_type.in?(IMAGE_CONTENT_TYPES) }
    errors.add(:images, IMAGE_TOO_BIG) if images.any? { |image| image.byte_size > MAX_IMAGE_SIZE }
  end

  # Answers to a sent issue are final: no new ones and no changes.
  def no_updates_after_delivery
    if issue_question&.issue&.sent?
      errors.add(:base, "This issue already went out, so you can't change your answer.")
    end
  end

  def end_sit_out
    IssueSkip.undo!(member, issue)
  end

  def request_link_previews
    LinkPreview.request(LinkPreview.urls_in(content))
  end
end
