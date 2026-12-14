require "test_helper"

class MailProviders::MailjetProviderTest < ActiveSupport::TestCase
  SUCCESS = { Messages: [ { Status: "success", To: [ { Email: "ana@example.com", MessageID: 1152921547879287282 } ] } ] }.freeze

  def provider(status = 200, body = SUCCESS)
    @requests = []
    transport = lambda do |json|
      @requests << JSON.parse(json)
      raise status if status.is_a?(Exception)

      [ status, {}, body.to_json ]
    end
    MailProviders::MailjetProvider.new(api_key: "key", secret_key: "secret", transport: transport)
  end

  def mail
    message = Mail.new do
      from "Book Club via MailPals <mail@mail.mailpals.net>"
      to "Ana <ana@example.com>"
      reply_to "MailPals <hi@mailpals.net>"
      subject "Book Club: Ana commented on your answer"
      text_part { body "Plain words" }
      html_part do
        content_type "text/html; charset=UTF-8"
        body "<p>Rich words</p>"
      end
    end
    message["List-Unsubscribe"] = "<https://mailpals.net/unsubscribe/x>"
    message["List-Unsubscribe-Post"] = "List-Unsubscribe=One-Click"
    message[ApplicationMailer::USER_HEADER] = "42"
    message
  end

  test "sends our rendered html and text with click tracking off" do
    message = mail
    provider.deliver(message)

    sent = @requests.sole.fetch("Messages").sole
    assert_equal({ "Email" => "mail@mail.mailpals.net", "Name" => "Book Club via MailPals" }, sent["From"])
    assert_equal [ { "Email" => "ana@example.com", "Name" => "Ana" } ], sent["To"]
    assert_equal({ "Email" => "hi@mailpals.net", "Name" => "MailPals" }, sent["ReplyTo"])
    assert_equal "Book Club: Ana commented on your answer", sent["Subject"]
    assert_equal "<p>Rich words</p>", sent["HTMLPart"]
    assert_equal "Plain words", sent["TextPart"]
    assert_equal "disabled", sent["TrackClicks"]
    assert_equal "<https://mailpals.net/unsubscribe/x>", sent.dig("Headers", "List-Unsubscribe")
    assert_equal "List-Unsubscribe=One-Click", sent.dig("Headers", "List-Unsubscribe-Post")
    assert_not sent["Headers"].keys.any? { |name| name.downcase.start_with?("x-mailpals-") }
    assert_equal "1152921547879287282", message.message_id
  end

  test "a 2xx whose message status is error is a rejection, not a send" do
    body = { Messages: [ { Status: "error", Errors: [ { ErrorCode: "send-0003", ErrorMessage: "At least To, Cc or Bcc" } ] } ] }
    message = mail
    refusal = assert_raises(MailProviders::Refused) { provider(201, body).deliver(message) }

    assert_equal :rejected, refusal.kind
    assert_equal "send-0003: At least To, Cc or Bcc", refusal.message
  end

  test "429 is a rate refusal" do
    assert_equal :rate, assert_raises(MailProviders::Refused) { provider(429, {}).deliver(mail) }.kind
  end

  test "a 400 is a rejection with Mailjet's error codes" do
    body = { Messages: [ { Status: "error", Errors: [ { ErrorCode: "mj-0013", ErrorMessage: "Invalid email" } ] } ] }
    refusal = assert_raises(MailProviders::Refused) { provider(400, body).deliver(mail) }

    assert_equal :rejected, refusal.kind
    assert_equal "mj-0013: Invalid email", refusal.message
  end

  test "bad credentials are a rejection, so the next provider tries" do
    refusal = assert_raises(MailProviders::Refused) { provider(401, { ErrorMessage: "API key authentication/authorization failure" }).deliver(mail) }

    assert_equal :rejected, refusal.kind
  end

  test "no connection is refused, and a read timeout or 5xx is raised as is" do
    assert_equal :unavailable, assert_raises(MailProviders::Refused) { provider(Errno::ECONNREFUSED.new).deliver(mail) }.kind
    assert_raises(Net::ReadTimeout) { provider(Net::ReadTimeout.new).deliver(mail) }
    assert_raises(MailProviders::MailjetProvider::Error) { provider(503, {}).deliver(mail) }
  end

  test "an email with attachments is refused without a request" do
    message = mail
    message.attachments["note.txt"] = "hi"

    assert_equal :rejected, assert_raises(MailProviders::Refused) { provider.deliver(message) }.kind
    assert_empty @requests
  end
end
