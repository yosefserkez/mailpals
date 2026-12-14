# Fetches one link's preview (LinkPreview#refresh!). A failed fetch marks the preview
# failed and is tried again a day later, the next time the link is saved; the job itself
# never retries, so a dead site can't fill the queue.
#
# Jobs share 3 threads inside Puma (config/queue.yml). One fetch at a time, after every
# other job, so a backfill or a slow site never holds up an email.
class LinkPreviewJob < ApplicationJob
  queue_as :default
  queue_with_priority 10
  limits_concurrency to: 1, key: ->(*) { "link-preview-fetch" }, duration: 1.minute
  discard_on ActiveJob::DeserializationError

  def perform(preview)
    preview.refresh! if preview.due?
  end
end
