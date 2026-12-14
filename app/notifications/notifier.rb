# Sends a Notification by the right channel. Every member event goes through here, so
# the rule about push and email lives in one place:
#
# - :push_or_email: a member we can reach by push (User#reachable_by_push?) gets the
#   push and no email. If the notification has no push (the paced nudges cover it), they
#   get nothing. If no device takes the push, the email goes instead.
# - :both: the email always, and the push to every device the member has.
# - :email: the email only.
#
# Emails go out through deliver_later (MailDeliveryJob), which waits and retries when
# every mail provider refuses, without sending the push again. Returns the channels used.
class Notifier
  # Decides and sends in a job, so the choice is made when it goes out: a reminder
  # that waited 3 hours checks reachability as it is then.
  def self.deliver_later(notification_class, *args, wait: nil, **kwargs)
    NotificationJob.set(wait: wait).perform_later(notification_class.name, *args, **kwargs)
  end

  def self.deliver(notification)
    return [] unless notification.deliverable?

    user = notification.user
    case notification.policy
    when :email
      send_email(notification)
    when :both
      pushed = push(notification)
      [ *("push" if pushed), *send_email(notification) ]
    when :push_or_email
      return send_email(notification) unless user.reachable_by_push?
      return [] if notification.push.nil?

      push(notification) ? [ "push" ] : send_email(notification)
    else
      raise ArgumentError, "Unknown notification policy: #{notification.policy.inspect}"
    end
  end

  def self.push(notification)
    push = notification.push
    push.present? && push.deliver_now.positive?
  end

  def self.send_email(notification)
    email = notification.email
    return [] unless email

    email.deliver_later
    [ "email" ]
  end
  private_class_method :push, :send_email
end
