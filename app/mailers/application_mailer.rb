class ApplicationMailer < ActionMailer::Base
  # Internal headers read by SentEmailObserver. The resend delivery method
  # (config/initializers/mailer.rb) strips them, so they never reach recipients.
  MAILER_HEADER = "X-Mailpals-Mailer".freeze
  ACTION_HEADER = "X-Mailpals-Action".freeze
  USER_HEADER = "X-Mailpals-User-Id".freeze
  BROADCAST_HEADER = "X-Mailpals-Broadcast-Id".freeze

  default from: "MailPals <mail@mail.mailpals.net>", reply_to: "MailPals <hi@mailpals.net>"
  layout "mailer"

  helper MailerHelper

  after_action :tag_sent_email

  # Members who use the app get a handoff token on every link in their email
  # (?h=...). On iOS the link opens in Safari, which then points the app at the same
  # page (AppHandoff). Everyone else gets clean links.
  def url_options
    options = super
    return options unless @recipient&.uses_app?

    options.merge(h: (@app_handoff_token ||= @recipient.generate_token_for(:app_handoff)))
  end

  private

  def tag_sent_email
    headers[MAILER_HEADER] = self.class.name
    headers[ACTION_HEADER] = action_name.to_s
  end

  # Links the sent-email log entry to the user who receives the message.
  def log_recipient(user)
    headers[USER_HEADER] = user.id.to_s if user
    @recipient = user
  end
end
