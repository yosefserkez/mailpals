# Sends through Brevo's transactional API (free plan: 300 a day). We send our own
# rendered HTML and text. Brevo needs no template and makes no contact for a send.
#
# Brevo is the last resort. Its free plan rewrites every link through its click
# tracker, and only Enterprise accounts can turn that off. The redirect still lands on
# mailpals.net with our click token, but Android then opens the link in the browser,
# not the app. Account mail (UserMailer: password resets, verification, invitations)
# carries sign-in and join tokens, so it never goes through Brevo's redirect.
#
# A 4xx means Brevo sent nothing, so the next provider may try. A 5xx or a read timeout
# may mean it did, so those are raised as is.
class MailProviders::BrevoProvider
  include MailProviders::MailParts

  ENDPOINT = URI("https://api.brevo.com/v3/smtp/email").freeze

  # Brevo's 400 codes for an allowance that is used up. Its error table lists
  # not_enough_credits ("Insufficient credits"), and 402 means "requires additional
  # credits". Neither is tied to the free plan's 300 a day in the docs. If the cap shows
  # up in the logs under another code, add it here.
  QUOTA_CODES = %w[not_enough_credits].freeze
  # A 400 code for an account Brevo is still reviewing. Try again later.
  WAIT_CODES = %w[account_under_validation].freeze
  SENDER_NAME_LIMIT = 70

  class Error < StandardError; end

  # transport: ->(json_body) { [status, headers, body] }, for tests.
  def initialize(api_key: ENV["BREVO_API_KEY"], transport: nil)
    @api_key = api_key
    @transport = transport || method(:post)
  end

  # Mailers whose emails never go through Brevo.
  SKIPPED_MAILERS = %w[UserMailer].freeze

  def name
    "brevo"
  end

  def accepts?(mail)
    SKIPPED_MAILERS.exclude?(mail[ApplicationMailer::MAILER_HEADER]&.value)
  end

  def deliver(mail)
    if mail.attachments.any?
      raise MailProviders::Refused.new("attachments are not supported", provider: name, kind: :rejected)
    end

    status, headers, body = @transport.call(payload(mail).to_json)
    data = parse_json(body)

    case status
    when 200..299
      mail.message_id = data["messageId"].to_s.delete_prefix("<").delete_suffix(">") if data["messageId"].present?
      mail
    when 429
      reset = headers["x-sib-ratelimit-reset"].to_i
      raise refused("rate limited", :rate, reset.positive? ? reset.seconds.from_now : nil)
    when 402
      raise refused(data["message"] || "payment required", :quota, MailProviders.next_midnight_utc)
    when 400..499
      code = data["code"].to_s
      message = [ code, data["message"] ].compact_blank.join(": ").presence || "HTTP #{status}"
      raise refused(message, :quota, MailProviders.next_midnight_utc) if QUOTA_CODES.include?(code)
      raise refused(message, :unavailable, 1.hour.from_now) if WAIT_CODES.include?(code)

      raise refused(message, :rejected)
    else
      raise Error, "Brevo returned HTTP #{status}: #{body.to_s.truncate(200)}"
    end
  rescue *MailProviders::CONNECTION_ERRORS => error
    raise refused("#{error.class}: #{error.message}", :unavailable, MailProviders::UNAVAILABLE_WAIT.from_now)
  end

  def payload(mail)
    {
      sender: sender(mail),
      to: addresses(mail[:to]),
      cc: addresses(mail[:cc]).presence,
      bcc: addresses(mail[:bcc]).presence,
      replyTo: addresses(mail[:reply_to]).first,
      subject: mail.subject,
      htmlContent: html_body(mail),
      textContent: text_body(mail),
      headers: passed_headers(mail).presence
    }.compact
  end

  private

  def refused(message, kind, retry_at = nil)
    MailProviders::Refused.new(message, provider: name, kind: kind, retry_at: retry_at)
  end

  def post(json)
    post_json(ENDPOINT, json, { "api-key" => @api_key.to_s })
  end

  def sender(mail)
    address = mail[:from].addrs.first
    { email: address.address, name: address.display_name&.truncate(SENDER_NAME_LIMIT, omission: "") }.compact
  end
end
