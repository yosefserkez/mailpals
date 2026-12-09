# Builds a broadcast's recipient rows (once) and enqueues one job per pending
# row. Also serves resume, so it is safe to run more than once.
class BroadcastDeliveryJob < ApplicationJob
  queue_as :default

  def perform(broadcast)
    return unless broadcast.sending?

    broadcast.build_recipients!
    broadcast.enqueue_pending_recipients!
    broadcast.finalize!
  end
end
