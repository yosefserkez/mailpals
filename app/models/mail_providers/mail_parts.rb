# Reads the parts of a Mail::Message that HTTP mail APIs take as JSON fields: the
# addresses, the HTML and text bodies, and the headers we may pass on. Used by the
# providers that don't take a raw message (Brevo, Mailjet).
module MailProviders::MailParts
  INTERNAL_PREFIX = "x-mailpals-".freeze
  # Our own X- headers, and one-click unsubscribe. Both APIs refuse standard headers.
  PASSED_HEADERS = /\A(x-|list-unsubscribe)/i

  private

  # [{ email:, name: }, ...] for a To, Cc, Bcc, From or Reply-To field.
  def addresses(field)
    return [] unless field.respond_to?(:addrs)

    field.addrs.map { |address| { email: address.address, name: address.display_name }.compact }
  end

  def html_body(mail)
    return mail.html_part&.decoded if mail.multipart?

    mail.body.decoded if mail.mime_type == "text/html"
  end

  def text_body(mail)
    return mail.text_part&.decoded if mail.multipart?

    mail.body.decoded if mail.mime_type == "text/plain"
  end

  # The X-Mailpals-* headers are only for SentEmailObserver, so they are dropped.
  def passed_headers(mail)
    mail.header_fields.each_with_object({}) do |field, headers|
      name = field.name.to_s
      next unless name.match?(PASSED_HEADERS)
      next if name.downcase.start_with?(INTERNAL_PREFIX)

      headers[name] = field.value.to_s
    end
  end

  def parse_json(body)
    JSON.parse(body.to_s)
  rescue JSON::ParserError
    {}
  end

  def post_json(uri, json, headers, open_timeout: 5, read_timeout: 15)
    request = Net::HTTP::Post.new(uri)
    headers.each { |name, value| request[name] = value }
    request["accept"] = "application/json"
    request["content-type"] = "application/json"
    request.body = json

    response = Net::HTTP.start(uri.host, uri.port, use_ssl: true, open_timeout: open_timeout, read_timeout: read_timeout) do |http|
      http.request(request)
    end
    [ response.code.to_i, response.each_header.to_h, response.body ]
  end
end
