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

# The mail providers, in the order to try them (MailProviders). Default: Resend only.
Rails.application.config.x.mail_providers = ENV.fetch("MAIL_PROVIDERS", "resend").split(",").map(&:strip).compact_blank

unknown = Rails.application.config.x.mail_providers - %w[resend mailjet brevo]
raise "Unknown MAIL_PROVIDERS: #{unknown.join(', ')}" if unknown.any?

# A fallback provider without its keys is left out, so mail still goes out through
# the rest. (Resend's key is checked above.) Names are spelled out here: app/models
# isn't loaded yet.
if Rails.env.production?
  { "mailjet" => %w[MAILJET_API_KEY MAILJET_SECRET_KEY], "brevo" => %w[BREVO_API_KEY] }.each do |provider, keys|
    next unless Rails.application.config.x.mail_providers.include?(provider)
    next if keys.all? { |key| ENV[key].present? }

    Rails.application.config.x.mail_providers -= [ provider ]
    Rails.logger.error("[mail] MAIL_PROVIDERS includes #{provider}, but #{keys.join(' or ')} is missing. Sending without it.")
  end
end

# Production delivers through :failover (MailProviders::FailoverDelivery). Like the
# observer proxy above, this class is not reloaded and looks up the reloadable one on
# each delivery.
class FailoverMailDelivery
  attr_accessor :settings

  def initialize(settings)
    @settings = settings
  end

  def deliver!(mail)
    MailProviders::FailoverDelivery.new.deliver!(mail)
  end
end

ActiveSupport.on_load(:action_mailer) { add_delivery_method :failover, FailoverMailDelivery }
