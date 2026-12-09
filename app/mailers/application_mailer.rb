class ApplicationMailer < ActionMailer::Base
  # Internal headers read by SentEmailObserver. The resend delivery method
  # (config/initializers/mailer.rb) strips them, so they never reach recipients.
  MAILER_HEADER = "X-Mailpals-Mailer".freeze
  ACTION_HEADER = "X-Mailpals-Action".freeze
  USER_HEADER = "X-Mailpals-User-Id".freeze
  BROADCAST_HEADER = "X-Mailpals-Broadcast-Id".freeze

  default from: "MailPals <mail@mail.mailpals.net>"
  layout "mailer"

  helper MailerHelper

  after_action :tag_sent_email

  private

  def tag_sent_email
    headers[MAILER_HEADER] = self.class.name
    headers[ACTION_HEADER] = action_name.to_s
  end

  # Links the sent-email log entry to the user who receives the message.
  def log_recipient(user)
    headers[USER_HEADER] = user.id.to_s if user
  end
end
