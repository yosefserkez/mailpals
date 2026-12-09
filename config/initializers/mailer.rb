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
