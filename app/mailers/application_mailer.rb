class ApplicationMailer < ActionMailer::Base
  # Internal headers read by SentEmailObserver. The resend delivery method
  # (config/initializers/mailer.rb) strips them, so they never reach recipients.
  MAILER_HEADER = "X-Mailpals-Mailer".freeze
  ACTION_HEADER = "X-Mailpals-Action".freeze
  USER_HEADER = "X-Mailpals-User-Id".freeze
  BROADCAST_HEADER = "X-Mailpals-Broadcast-Id".freeze
  CLICK_HEADER = "X-Mailpals-Click-Token".freeze

  FROM_ADDRESS = "mail@mail.mailpals.net".freeze
  default from: "MailPals <#{FROM_ADDRESS}>", reply_to: "MailPals <hi@mailpals.net>"
  layout "mailer"

  # Retries sends that Resend refuses for a rate limit or quota.
  self.delivery_job = MailDeliveryJob

  helper MailerHelper

  after_action :tag_sent_email

  # A club's emails come from the club: "Book Club via MailPals" in bold in the inbox,
  # so when several clubs' newsletters land at once you can tell them apart at a glance.
  # Same address, so replies, SPF and DKIM don't change.
  #
  # The name drops < > " \ , ; first: Resend refuses a From whose name holds a <, even
  # quoted ("Trail Fam <3"), and the rest trip up other address parsers.
  def club_from(club)
    from_name(club.title)
  end

  # Every link in an email carries a click token (?e=...). ApplicationController
  # records the first click on the sent_emails row and drops it from the address bar.
  # Links stay on mailpals.net, so Android still opens them in the installed app.
  #
  # Members who use the app also get a handoff token (?h=...). On iOS the link opens
  # in Safari, which then points the app at the same page (AppHandoff).
  def url_options
    options = super.merge(e: click_token)
    return options unless @recipient&.uses_app?

    options.merge(h: (@app_handoff_token ||= @recipient.generate_token_for(:app_handoff)))
  end

  private

  def from_name(name)
    name = plain(name)
    return "MailPals <#{FROM_ADDRESS}>" if name.blank?

    email_address_with_name(FROM_ADDRESS, "#{name} via MailPals")
  end

  # A name fit for a header: one line, none of the characters address parsers trip on.
  def plain(name)
    name.to_s.gsub(/[[:cntrl:]]/, " ").gsub(/[<>"\\,;]/, "").squish
  end

  def tag_sent_email
    headers[MAILER_HEADER] = self.class.name
    headers[ACTION_HEADER] = action_name.to_s
    headers[CLICK_HEADER] = @click_token if @click_token
  end

  def click_token
    @click_token ||= SecureRandom.base58(20)
  end

  # Links the sent-email log entry to the user who receives the message.
  def log_recipient(user)
    headers[USER_HEADER] = user.id.to_s if user
    @recipient = user
  end
end
