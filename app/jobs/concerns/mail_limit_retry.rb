# Retries a job when every mail provider refused a send (MailProviders::AllRefused):
# rate limits, spent quotas or no connection. The job waits until the earliest time a
# provider gave, or backs off on the attempt count when none gave one. Waits of more
# than a few minutes get up to 30 minutes of jitter, so a backlog doesn't all hit the
# per-second limit at midnight. When no provider can take the email at all, or after
# MAX_ATTEMPTS, the job calls mail_limit_exhausted. That re-raises by default, so the
# job lands in Solid Queue's failed executions.
module MailLimitRetry
  extend ActiveSupport::Concern

  MAX_ATTEMPTS = 10
  QUOTA_JITTER = 30.minutes
  LONG_WAIT = 10.minutes

  included do
    rescue_from MailProviders::AllRefused do |error|
      wait = MailLimitRetry.wait_for(error, executions) if executions < MAX_ATTEMPTS
      if wait
        Rails.logger.warn("#{self.class.name} #{job_id}: #{error.message}, retry in #{wait.to_i}s")
        retry_job(wait: wait, error: error)
      else
        mail_limit_exhausted(error)
      end
    end
  end

  # Seconds to wait, or nil when no provider will take the email.
  def self.wait_for(error, executions, now: Time.current)
    return unless error.retryable?

    seconds = error.retry_at ? [ error.retry_at - now, 0 ].max : executions**2
    jitter = seconds > LONG_WAIT ? rand(QUOTA_JITTER.to_i) : rand(0.0..1.0)
    (seconds + jitter).seconds
  end

  private

  def mail_limit_exhausted(error)
    raise error
  end
end
