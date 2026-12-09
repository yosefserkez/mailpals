# Sends one nudge to each of the user's devices and drops devices the push service
# says are gone. No retries: a retry would resend to devices that already got it.
class PushDeliveryJob < ApplicationJob
  queue_as :default
  discard_on ActiveJob::DeserializationError

  NETWORK_ERRORS = [ WebPush::Error, Net::OpenTimeout, Net::ReadTimeout, SocketError,
                     SystemCallError, OpenSSL::SSL::SSLError ].freeze

  def perform(user, payload)
    return unless PushSubscription.enabled?

    # The badge on the home screen icon: open issues still waiting for this user.
    # Declarative Web Push wants it as a string inside the notification.
    notification = payload.fetch(:notification).merge(app_badge: user.issues_awaiting_answer.count.to_s)
    payload = payload.merge(notification: notification)

    user.push_subscriptions.find_each do |subscription|
      subscription.deliver(payload)
    rescue WebPush::ExpiredSubscription, WebPush::InvalidSubscription
      subscription.destroy
    rescue *NETWORK_ERRORS => error
      Rails.logger.warn("[push] #{error.class} for subscription #{subscription.id}: #{error.message}")
    end
  end
end
