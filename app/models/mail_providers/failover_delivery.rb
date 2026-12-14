# Sends one email through the first provider that takes it (MailProviders). The
# :failover delivery method (config/initializers/mailer.rb) calls this.
#
# A provider can turn down some emails up front (accepts?). A provider that refuses
# goes to the end of the line for this email only. A provider that says its quota is
# spent is skipped by every email until the time it gave. When all refuse, AllRefused
# goes up to the job, which waits and tries again. MailProviders::Monitor counts and
# reports what goes wrong, and alerts the admins.
class MailProviders::FailoverDelivery
  PROVIDER_HEADER = "X-Mailpals-Provider".freeze

  def initialize(providers = MailProviders.enabled)
    @providers = providers
  end

  def deliver!(mail)
    refusals = []

    @providers.each do |provider|
      unless provider.accepts?(mail)
        refusals << MailProviders::Refused.new("does not take this email", provider: provider.name, kind: :skipped)
        next
      end

      if (spent_until = MailProviders::Spent.until(provider.name))
        refusals << MailProviders::Refused.new("quota spent", provider: provider.name, kind: :quota, retry_at: spent_until)
        next
      end

      begin
        provider.deliver(mail)
      rescue MailProviders::Refused => refusal
        MailProviders::Spent.mark(provider.name, refusal.retry_at) if refusal.kind == :quota
        Rails.logger.warn("[mail] #{provider.name} refused (#{refusal.kind}): #{refusal.message}")
        watch { MailProviders::Monitor.refused(refusal) }
        refusals << refusal
        next
      rescue StandardError => error
        Rails.logger.error("[mail] #{provider.name} failed: #{error.class}: #{error.message}")
        watch { MailProviders::Monitor.failed(provider.name, error) }
        raise
      end

      # Read by SentEmailObserver after delivery. Set after the send, so no provider sees it.
      mail[PROVIDER_HEADER] = provider.name
      return mail
    end

    error = MailProviders::AllRefused.new(refusals)
    watch { MailProviders::Monitor.all_refused(error) }
    raise error
  end

  private

  # Monitoring must never stop or change a delivery.
  def watch
    yield
  rescue StandardError => error
    Rails.logger.error("[mail] monitor failed: #{error.class}: #{error.message}")
  end
end
