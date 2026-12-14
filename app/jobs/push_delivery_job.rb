# Sends one nudge to each of the user's devices and drops devices the push service
# says are gone (PushNotification.deliver_payload). No retries: a retry would resend to
# devices that already got it.
class PushDeliveryJob < ApplicationJob
  queue_as :default
  discard_on ActiveJob::DeserializationError

  def perform(user, payload)
    return unless PushSubscription.enabled?

    PushNotification.deliver_payload(user, payload.deep_symbolize_keys)
  end
end
