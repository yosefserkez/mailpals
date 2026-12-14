require "test_helper"

class MailProviders::BrevoProviderTest < ActiveSupport::TestCase
  def provider(status = 201, body = { messageId: "<202612142105.615@smtp-relay.mailin.fr>" }, headers = {})
    @requests = []
    transport = lambda do |json|
      @requests << JSON.parse(json)
      raise status if status.is_a?(Exception)

      [ status, headers, body.to_json ]
    end
    MailProviders::BrevoProvider.new(api_key: "test", transport: transport)
  end

  def mail
    message = Mail.new do
      from "Book Club via MailPals <mail@mail.mailpals.net>"
      to "Ana <ana@example.com>"
      reply_to "MailPals <hi@mailpals.net>"
      subject "Book Club: new questions are open"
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

  test "sends our rendered html and text with the sender, reply-to and unsubscribe headers" do
    message = mail
    provider.deliver(message)

    request = @requests.sole
    assert_equal({ "email" => "mail@mail.mailpals.net", "name" => "Book Club via MailPals" }, request["sender"])
    assert_equal [ { "email" => "ana@example.com", "name" => "Ana" } ], request["to"]
    assert_equal({ "email" => "hi@mailpals.net", "name" => "MailPals" }, request["replyTo"])
    assert_equal "Book Club: new questions are open", request["subject"]
    assert_equal "<p>Rich words</p>", request["htmlContent"]
    assert_equal "Plain words", request["textContent"]
    assert_nil request["templateId"]
    assert_equal "<https://mailpals.net/unsubscribe/x>", request.dig("headers", "List-Unsubscribe")
    assert_equal "List-Unsubscribe=One-Click", request.dig("headers", "List-Unsubscribe-Post")
    assert_not request["headers"].keys.any? { |name| name.downcase.start_with?("x-mailpals-") }
    assert_equal "202612142105.615@smtp-relay.mailin.fr", message.message_id
  end

  test "a long club name is cut to Brevo's sender name limit" do
    message = mail
    message.from = "#{'A' * 90} via MailPals <mail@mail.mailpals.net>"
    provider.deliver(message)

    assert_equal MailProviders::BrevoProvider::SENDER_NAME_LIMIT, @requests.sole.dig("sender", "name").length
  end

  test "429 is a rate refusal until the reset header" do
    freeze_time do
      refusal = assert_raises(MailProviders::Refused) { provider(429, {}, { "x-sib-ratelimit-reset" => "4" }).deliver(mail) }

      assert_equal :rate, refusal.kind
      assert_equal 4.seconds.from_now, refusal.retry_at
    end
  end

  test "spent credits are a quota refusal until midnight UTC" do
    travel_to Time.utc(2026, 12, 9, 15, 0) do
      refusal = assert_raises(MailProviders::Refused) do
        provider(400, { code: "not_enough_credits", message: "Insufficient credits" }).deliver(mail)
      end

      assert_equal :quota, refusal.kind
      assert_equal Time.utc(2026, 12, 10), refusal.retry_at
    end
  end

  test "another 400 is a rejection" do
    refusal = assert_raises(MailProviders::Refused) { provider(400, { code: "invalid_parameter", message: "bad" }).deliver(mail) }

    assert_equal :rejected, refusal.kind
    assert_equal "invalid_parameter: bad", refusal.message
  end

  test "no connection is refused, and a read timeout or 5xx is raised as is" do
    assert_equal :unavailable, assert_raises(MailProviders::Refused) { provider(Net::OpenTimeout.new).deliver(mail) }.kind
    assert_raises(Net::ReadTimeout) { provider(Net::ReadTimeout.new).deliver(mail) }
    assert_raises(MailProviders::BrevoProvider::Error) { provider(502, {}).deliver(mail) }
  end

  test "an email with attachments is refused without a request" do
    message = mail
    message.attachments["note.txt"] = "hi"

    assert_equal :rejected, assert_raises(MailProviders::Refused) { provider.deliver(message) }.kind
    assert_empty @requests
  end

  test "account mail never goes through Brevo's link redirect" do
    reset = UserMailer.with(user: create_user).password_reset.message

    assert_not MailProviders::BrevoProvider.new(api_key: "test").accepts?(reset)
    assert MailProviders::BrevoProvider.new(api_key: "test").accepts?(mail)
  end
end
