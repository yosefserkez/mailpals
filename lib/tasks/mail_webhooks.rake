# Points Mailjet's and Brevo's event webhooks at /webhooks/<provider>/:token on
# mailpals.net (Webhooks::MailjetController, Webhooks::BrevoController). Safe to run
# again: it updates the webhooks it finds and creates the missing ones. Needs
# MAIL_WEBHOOK_TOKEN and each provider's keys. WEBHOOK_HOST overrides the host.
namespace :mail do
  desc "Register the Mailjet and Brevo event webhooks"
  task webhooks: :environment do
    token = ENV.fetch("MAIL_WEBHOOK_TOKEN") { abort "Set MAIL_WEBHOOK_TOKEN" }
    host = ENV.fetch("WEBHOOK_HOST", "https://mailpals.net")

    # Brevo answers its list call with 400 document_not_found when there are none.
    api = lambda do |method, url, headers, body = nil, none_found: false|
      uri = URI(url)
      request = Net::HTTP.const_get(method.to_s.capitalize).new(uri)
      headers.each { |name, value| request[name] = value }
      request["content-type"] = "application/json"
      request["accept"] = "application/json"
      request.body = body.to_json if body
      response = Net::HTTP.start(uri.host, uri.port, use_ssl: true) { |http| http.request(request) }
      return {} if none_found && response.code == "400" && response.body.include?("document_not_found")
      abort "#{method.upcase} #{uri.path} failed: HTTP #{response.code} #{response.body}" unless response.code.start_with?("2")
      response.body.present? ? JSON.parse(response.body) : {}
    end

    if ENV["MAILJET_API_KEY"].present?
      credentials = "#{ENV['MAILJET_API_KEY']}:#{ENV.fetch('MAILJET_SECRET_KEY')}"
      auth = { "authorization" => "Basic #{Base64.strict_encode64(credentials)}" }
      url = "#{host}/webhooks/mailjet/#{token}"
      existing = api.call(:get, "https://api.mailjet.com/v3/REST/eventcallbackurl?Limit=100", auth).fetch("Data", [])
      %w[sent open click bounce spam blocked unsub].each do |type|
        # Version 2 batches events into one array per request.
        body = { EventType: type, Url: url, Version: 2, Status: "alive", IsBackup: false }
        if (callback = existing.find { |c| c["EventType"] == type && !c["IsBackup"] })
          api.call(:put, "https://api.mailjet.com/v3/REST/eventcallbackurl/#{callback['ID']}", auth, body)
        else
          api.call(:post, "https://api.mailjet.com/v3/REST/eventcallbackurl", auth, body)
        end
      end
      puts "Mailjet: 7 event types -> #{host}/webhooks/mailjet/…"
    else
      puts "Mailjet: skipped (no MAILJET_API_KEY)"
    end

    if ENV["BREVO_API_KEY"].present?
      auth = { "api-key" => ENV["BREVO_API_KEY"] }
      url = "#{host}/webhooks/brevo/#{token}"
      events = %w[sent delivered hardBounce softBounce blocked spam invalid deferred click opened uniqueOpened unsubscribed]
      body = { url: url, events: events, description: "MailPals events" }
      existing = api.call(:get, "https://api.brevo.com/v3/webhooks?type=transactional", auth, none_found: true).fetch("webhooks", [])
      if (hook = existing.find { |h| h["url"].to_s.start_with?("#{host}/webhooks/brevo/") })
        api.call(:put, "https://api.brevo.com/v3/webhooks/#{hook['id']}", auth, body)
      else
        api.call(:post, "https://api.brevo.com/v3/webhooks", auth, body.merge(type: "transactional"))
      end
      puts "Brevo: #{events.size} event types -> #{host}/webhooks/brevo/…"
    else
      puts "Brevo: skipped (no BREVO_API_KEY)"
    end
  end
end
