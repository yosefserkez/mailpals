if Rails.env.production? && !defined?(Rake) && !ENV["SECRET_KEY_BASE_DUMMY"]
  Resend.api_key = ENV.fetch("RESEND_API_KEY") { raise "Missing RESEND_API_KEY environment variable" }
else
  Resend.api_key = ENV["RESEND_API_KEY"] || "dummy_key_for_non_production"
end

# Log every delivered email. This proxy is not reloaded, and it looks up
# SentEmailObserver on each delivery, so code reloads in development never
# register a second observer.
module SentEmailLogging
  def self.delivered_email(message)
    SentEmailObserver.delivered_email(message)
  end
end

ActiveSupport.on_load(:action_mailer) { register_observer(SentEmailLogging) }

# Resend 1.x forwards every custom header to the recipient. The X-Mailpals-* headers
# exist only for SentEmailObserver, so drop them from the API payload.
class InternalHeaderFilteringResendMailer < Resend::Mailer
  INTERNAL_PREFIX = "x-mailpals-".freeze

  def unignored_headers(mail)
    super.reject { |header| header.name.to_s.downcase.start_with?(INTERNAL_PREFIX) }
  end
end

ActiveSupport.on_load(:action_mailer) { add_delivery_method :resend, InternalHeaderFilteringResendMailer }
