# Fetches one link's preview (LinkPreview#refresh!). A failed fetch marks the preview
# failed and is tried again a day later, the next time the link is saved; the job itself
# never retries, so a dead site can't fill the queue.
class LinkPreviewJob < ApplicationJob
  queue_as :default
  discard_on ActiveJob::DeserializationError

  def perform(preview)
    preview.refresh! if preview.due?
  end
end
