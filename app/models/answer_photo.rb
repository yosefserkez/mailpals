# Checks and stores one photo. The answer form calls this the moment a member picks a
# photo, and the photo joins their draft (AnswerDraft), so Save doesn't wait on uploads.
module AnswerPhoto
  class Invalid < StandardError; end
  class UploadFailed < StandardError; end

  # Returns the stored blob. Raises Invalid for a bad file and UploadFailed when storage
  # is down.
  def self.store!(file, member:)
    raise Invalid, "Pick a photo to add." unless file.respond_to?(:original_filename)
    check!(content_type: file.content_type, byte_size: file.size)

    blob = begin
      ActiveStorage::Blob.create_and_upload!(io: file, filename: file.original_filename, content_type: file.content_type)
    rescue StandardError => error
      raise if error.is_a?(ActiveRecord::ActiveRecordError)

      Rails.error.report(error, handled: true, context: { member_id: member.id })
      raise UploadFailed, "That photo didn't upload. Something went wrong. Try again."
    end

    # The stored type comes from the file's bytes, not from what the browser claimed.
    begin
      check!(content_type: blob.content_type, byte_size: blob.byte_size)
    rescue Invalid
      blob.purge_later
      raise
    end
    blob
  end

  def self.check!(content_type:, byte_size:)
    raise Invalid, "Photos #{Answer::WRONG_IMAGE_TYPE}." unless content_type.in?(Answer::IMAGE_CONTENT_TYPES)
    raise Invalid, "Photos #{Answer::IMAGE_TOO_BIG}." if byte_size > Answer::MAX_IMAGE_SIZE
  end
end
