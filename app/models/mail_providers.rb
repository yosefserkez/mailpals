# The services that send our email, tried in order (MAIL_PROVIDERS, default "resend").
# FailoverDelivery hands each email to the first provider that takes it. A provider
# raises Refused only when it is sure it sent nothing, so the next one can try without
# a duplicate. Any other error (a read timeout, a 5xx) may mean the mail went out, so
# it is raised as is and never sent again by another provider.
module MailProviders
  PROVIDERS = {
    "resend" => "MailProviders::ResendProvider",
    "mailjet" => "MailProviders::MailjetProvider",
    "brevo" => "MailProviders::BrevoProvider"
  }.freeze

  # Errors raised before a request reaches the provider: nothing was sent.
  CONNECTION_ERRORS = [ SocketError, Errno::ECONNREFUSED, Errno::EHOSTUNREACH, Errno::ENETUNREACH,
                        Net::OpenTimeout ].freeze

  # How long to leave a provider alone after a connection error.
  UNAVAILABLE_WAIT = 5.minutes

  # The provider sent nothing. kind is :rate (per-second limit), :quota (daily or
  # monthly allowance spent), :unavailable (no connection), :rejected (it refused this
  # email) or :skipped (it doesn't take this kind of email, see accepts?). retry_at is
  # nil when the provider gave no time.
  class Refused < StandardError
    attr_reader :provider, :kind, :retry_at

    def initialize(message, provider:, kind:, retry_at: nil)
      super(message)
      @provider = provider
      @kind = kind
      @retry_at = retry_at
    end

    def retryable?
      %i[rejected skipped].exclude?(kind)
    end
  end

  # Every provider refused the email. The job retries at the earliest time a provider
  # gave, or backs off when none gave one (MailLimitRetry).
  class AllRefused < StandardError
    attr_reader :refusals

    def initialize(refusals)
      @refusals = refusals
      super(refusals.map { |refusal| "#{refusal.provider}: #{refusal.message}" }.join("; ").presence || "No mail provider is configured")
    end

    def retryable?
      refusals.any?(&:retryable?)
    end

    def retry_at
      refusals.select(&:retryable?).filter_map(&:retry_at).min
    end
  end

  def self.names
    Rails.application.config.x.mail_providers
  end

  def self.enabled
    names.map { |name| PROVIDERS.fetch(name).constantize.new }
  end

  def self.next_midnight_utc(now = Time.current)
    now.utc.tomorrow.beginning_of_day
  end

  # A provider whose quota is spent is skipped until the time it gave, without a request.
  module Spent
    def self.mark(provider, until_time)
      return if until_time.nil? || until_time <= Time.current

      Rails.cache.write(key(provider), until_time, expires_at: until_time)
    end

    def self.until(provider)
      time = Rails.cache.read(key(provider))
      time if time&.future?
    end

    def self.key(provider)
      "mail_provider_spent:#{provider}"
    end
  end
end
