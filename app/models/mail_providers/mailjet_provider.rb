# Sends through Mailjet's Send API v3.1 (free plan: 200 a day, 6,000 a month). We send
# our own rendered HTML and text, with click tracking off for each message, so links
# stay on mailpals.net (checked with a real send). Mailjet goes after Resend and before
# Brevo, whose free plan can't turn click tracking off.
#
# A 4xx means Mailjet sent nothing, so the next provider may try. A 5xx or a read
# timeout may mean it did, so those are raised as is.
class MailProviders::MailjetProvider
  include MailProviders::MailParts

  ENDPOINT = URI("https://api.mailjet.com/v3.1/send").freeze

  # Mailjet's error codes for an allowance that is used up. Mailjet doesn't document the
  # code for its free plan's daily cap: add it here when we see it in the logs.
  QUOTA_CODES = %w[].freeze

  class Error < StandardError; end

  # transport: ->(json_body) { [status, headers, body] }, for tests.
  def initialize(api_key: ENV["MAILJET_API_KEY"], secret_key: ENV["MAILJET_SECRET_KEY"], transport: nil)
    @api_key = api_key
    @secret_key = secret_key
    @transport = transport || method(:post)
  end

  def name
    "mailjet"
  end

  def accepts?(_mail)
    true
  end

  def deliver(mail)
    if mail.attachments.any?
      raise MailProviders::Refused.new("attachments are not supported", provider: name, kind: :rejected)
    end

    status, _headers, body = @transport.call({ Messages: [ message(mail) ] }.to_json)
    data = parse_json(body)

    case status
    when 200..299
      id = data.dig("Messages", 0, "To", 0, "MessageID")
      mail.message_id = id.to_s if id.present?
      mail
    when 429
      raise refused("rate limited", :rate)
    when 400..499
      errors = Array(data.dig("Messages", 0, "Errors"))
      codes = errors.filter_map { |error| error["ErrorCode"] }
      message = errors.filter_map { |error| [ error["ErrorCode"], error["ErrorMessage"] ].compact.join(": ") }.join("; ")
      message = [ data["ErrorMessage"], message ].compact_blank.join(" ").presence || "HTTP #{status}"
      raise refused(message, :quota, MailProviders.next_midnight_utc) if codes.intersect?(QUOTA_CODES)

      raise refused(message, :rejected)
    else
      raise Error, "Mailjet returned HTTP #{status}: #{body.to_s.truncate(200)}"
    end
  rescue *MailProviders::CONNECTION_ERRORS => error
    raise refused("#{error.class}: #{error.message}", :unavailable, MailProviders::UNAVAILABLE_WAIT.from_now)
  end

  def message(mail)
    {
      From: to_mailjet(addresses(mail[:from]).first),
      To: addresses(mail[:to]).map { |address| to_mailjet(address) },
      Cc: addresses(mail[:cc]).map { |address| to_mailjet(address) }.presence,
      Bcc: addresses(mail[:bcc]).map { |address| to_mailjet(address) }.presence,
      ReplyTo: to_mailjet(addresses(mail[:reply_to]).first),
      Subject: mail.subject,
      HTMLPart: html_body(mail),
      TextPart: text_body(mail),
      Headers: passed_headers(mail).presence,
      TrackClicks: "disabled"
    }.compact
  end

  private

  def refused(message, kind, retry_at = nil)
    MailProviders::Refused.new(message, provider: name, kind: kind, retry_at: retry_at)
  end

  def to_mailjet(address)
    return unless address

    { Email: address[:email], Name: address[:name] }.compact
  end

  def post(json)
    credentials = Base64.strict_encode64("#{@api_key}:#{@secret_key}")
    post_json(ENDPOINT, json, { "authorization" => "Basic #{credentials}" })
  end
end
