# Builds one Notification when it runs and hands it to Notifier.deliver. A record gone
# since it was queued (a comment deleted, a member removed) drops it.
class NotificationJob < ApplicationJob
  queue_as :default
  discard_on ActiveJob::DeserializationError

  def perform(notification_class, *args, **kwargs)
    klass = notification_class.safe_constantize
    raise ArgumentError, "Not a notification: #{notification_class}" unless klass && klass < Notification

    Notifier.deliver(klass.new(*args, **kwargs))
  end
end
