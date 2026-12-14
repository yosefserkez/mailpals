require "test_helper"

# Runs each provider's real HTTP path with Net::HTTP stubbed, so the request it builds
# (URL, auth header, JSON) is checked, not only the payload.
class MailProviders::MailPartsTest < ActiveSupport::TestCase
  FakeResponse = Struct.new(:code, :body) do
    def each_header
      {}
    end
  end

  def capture_request(body)
    requests = []
    http = Object.new
    http.define_singleton_method(:request) do |request|
      requests << request
      FakeResponse.new("200", body)
    end
    stub_method(Net::HTTP, :start, ->(*_args, **_options, &block) { block.call(http) }) { yield }
    requests.sole
  end

  def mail
    Mail.new(from: "MailPals <mail@mail.mailpals.net>", to: "ana@example.com", subject: "Hi", body: "Hello")
  end

  test "Mailjet posts to v3.1/send with basic auth" do
    body = { Messages: [ { Status: "success", To: [ { MessageID: 7 } ] } ] }.to_json
    request = capture_request(body) do
      MailProviders::MailjetProvider.new(api_key: "key", secret_key: "secret").deliver(mail)
    end

    assert_equal "/v3.1/send", request.path
    assert_equal "Basic #{Base64.strict_encode64('key:secret')}", request["authorization"]
    assert_equal "Hi", JSON.parse(request.body).dig("Messages", 0, "Subject")
  end

  test "Brevo posts to v3/smtp/email with its api-key header" do
    request = capture_request({ messageId: "<1@relay>" }.to_json) do
      MailProviders::BrevoProvider.new(api_key: "key").deliver(mail)
    end

    assert_equal "/v3/smtp/email", request.path
    assert_equal "key", request["api-key"]
    assert_equal "Hi", JSON.parse(request.body)["subject"]
  end
end
