# Sends one email through the first provider that takes it (MailProviders). The
# :failover delivery method (config/initializers/mailer.rb) calls this.
#
# A provider can turn down some emails up front (accepts?). A provider that refuses
# goes to the end of the line for this email only. A provider that says its quota is
# spent is skipped by every email until the time it gave. When all refuse, AllRefused
# goes up to the job, which waits and tries again.
class MailProviders::FailoverDelivery
  PROVIDER_HEADER = "X-Mailpals-Provider".freeze

  def initialize(providers = MailProviders.enabled)
    @providers = providers
  end

  def deliver!(mail)
    refusals = []

    @providers.each do |provider|
      unless provider.accepts?(mail)
        refusals << MailProviders::Refused.new("does not take this email", provider: provider.name, kind: :rejected)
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
        refusals << refusal
        next
      end

      # Read by SentEmailObserver after delivery. Set after the send, so no provider sees it.
      mail[PROVIDER_HEADER] = provider.name
      return mail
    end

    raise MailProviders::AllRefused.new(refusals)
  end
end
