# Watches the mail providers for FailoverDelivery. It counts every refusal by provider
# and kind for the day (shown on /admin/system), reports the unexpected ones to
# Rails.error (Solid Errors, /admin/errors) and alerts the admins (AdminAlert) when
# something needs a look:
#
# - a provider's quota is spent (once a day per provider): mail goes to the next one.
# - a provider failed in a way that may mean the email went out (5xx, read timeout).
# - no provider will send: emails wait and retry. This alert goes out by push too.
#
# Rate limits are expected and only counted. Skips (a provider that doesn't take
# that kind of email) are not counted.
module MailProviders::Monitor
  KINDS = %i[rate quota unavailable rejected].freeze
  COUNTER_TTL = 3.days

  module_function

  def refused(refusal)
    return if refusal.kind == :skipped

    Rails.cache.increment(counter_key(refusal.provider, refusal.kind), 1, expires_in: COUNTER_TTL)
    case refusal.kind
    when :quota
      AdminAlert.notify("mail_quota:#{refusal.provider}:#{Time.current.utc.to_date}", throttle: 1.day,
                        subject: "#{refusal.provider.capitalize}'s sending quota is spent",
                        body: "#{refusal.provider.capitalize} said: #{refusal.message}. Mail goes to the next provider " \
                              "(#{MailProviders.names.join(' > ')}) until #{refusal.retry_at&.utc&.strftime('%H:%M UTC on %b %-d') || 'it recovers'}.")
    when :unavailable, :rejected
      Rails.error.report(refusal, handled: true, severity: :warning, context: { provider: refusal.provider, kind: refusal.kind })
    end
  end

  # A provider raised an error that is not a refusal: it may have sent the email, so no
  # other provider tries. The job fails and Rails reports the error too.
  def failed(provider, error)
    Rails.cache.increment(counter_key(provider, :failed), 1, expires_in: COUNTER_TTL)
    AdminAlert.notify("mail_failed:#{provider}", throttle: 6.hours,
                      subject: "#{provider.capitalize} failed to send an email",
                      body: "#{error.class}: #{error.message.truncate(300)}. The email may have gone out, so no other " \
                            "provider tried it. The job is in failed jobs (/jobs).")
  end

  def all_refused(error)
    Rails.cache.increment(counter_key("all", :refused), 1, expires_in: COUNTER_TTL)
    Rails.error.report(error, handled: true, severity: :error, context: { providers: MailProviders.names })
    AdminAlert.notify("mail_all_refused", throttle: 1.hour,
                      subject: "No mail provider will send",
                      body: "Every provider refused an email: #{error.message.truncate(400)}. " \
                            "Emails wait and retry #{error.retryable? ? 'when a provider is free' : 'never: none will take them'}.")
  end

  # { "resend" => { rate: 0, quota: 1, ... , failed: 0 }, "all" => { refused: 0 } } for a UTC day.
  def counts(date = Time.current.utc.to_date)
    rows = (MailProviders.names | MailProviders::PROVIDERS.keys).index_with do |provider|
      (KINDS + [ :failed ]).index_with { |kind| Rails.cache.read(counter_key(provider, kind, date)).to_i }
    end
    rows.merge("all" => { refused: Rails.cache.read(counter_key("all", :refused, date)).to_i })
  end

  def counter_key(provider, kind, date = Time.current.utc.to_date)
    "mail_monitor:#{date}:#{provider}:#{kind}"
  end
end
