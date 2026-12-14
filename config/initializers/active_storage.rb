# A photo's analyze and resize jobs can run after its file is gone: the member removed
# it a moment after picking it, or it's one of the photos saved with no file before the
# storage fix (bin/rails photos:missing). Retrying can't bring the file back, so drop the
# job and leave a log line instead of a failed job.
Rails.application.config.to_prepare do
  [ ActiveStorage::AnalyzeJob, ActiveStorage::TransformJob ].each do |job_class|
    job_class.discard_on ActiveStorage::FileNotFoundError do |job, error|
      blob = job.arguments.first
      Rails.logger.warn "#{job.class.name}: file missing for blob #{blob.try(:id)} (#{blob.try(:key)}), skipped: #{error.message}"
    end
  end
end
