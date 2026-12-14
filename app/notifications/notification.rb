# One thing a member should hear about, such as a comment on their answer. Notifier
# picks the channel. Each subclass says who it's for, whether it still applies, and
# what it looks like as an email and as a push:
#
# - user: who gets it.
# - deliverable?: false when it no longer applies (the member left, the club paused).
# - email: the mailer message (ActionMailer::MessageDelivery), or nil.
# - push: a PushNotification, or nil when the paced nudges (NudgePlanner) already cover it.
# - policy:
#   - :push_or_email: a push to members we can reach by push, else the email.
#   - :both: the email always, and a push to any device too (the newsletter).
#   - :email: email only.
#
# A new channel is a new method here and a branch in Notifier.
class Notification
  class_attribute :policy, default: :push_or_email

  def user
    raise NotImplementedError
  end

  def deliverable?
    true
  end

  def email
    nil
  end

  def push
    nil
  end
end
