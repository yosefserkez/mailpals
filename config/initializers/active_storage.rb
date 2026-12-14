# A photo's analyze and resize jobs can run after its file is gone: the member removed
# it a moment after picking it, or it's one of the photos saved with no file before the
# storage fix (bin/rails photos:missing). Retrying can't bring the file back, so drop the
# job and leave a log line instead of a failed job.
#
# Every upload queues an analyze job, so it is the first to learn that an answer or draft
# photo has no file. It deletes that photo's records, as photos:missing REMOVE=1 does, so
# the issue page and the email leave the photo out instead of showing a broken image.
Rails.application.config.to_prepare do
  [ ActiveStorage::AnalyzeJob, ActiveStorage::TransformJob ].each do |job_class|
    job_class.discard_on ActiveStorage::FileNotFoundError do |job, error|
      blob = job.arguments.first
      Rails.logger.warn "#{job.class.name}: file missing for blob #{blob.try(:id)} (#{blob.try(:key)}), skipped: #{error.message}"
      next unless job.is_a?(ActiveStorage::AnalyzeJob) && blob.is_a?(ActiveStorage::Blob)

      photos = ActiveStorage::Attachment.where(blob_id: blob.id, record_type: %w[Answer AnswerDraft], name: "images")
      next unless photos.exists?

      Rails.logger.warn "ActiveStorage::AnalyzeJob: removed photo #{blob.id} from #{photos.pluck(:record_type, :record_id).inspect}"
      photos.delete_all # SQL deletes: there is no file to purge
      # The row only: Blob#delete would delete the (missing) file, not the record.
      ActiveStorage::Blob.where(id: blob.id).delete_all if ActiveStorage::Attachment.where(blob_id: blob.id).none?
    end
  end
end
