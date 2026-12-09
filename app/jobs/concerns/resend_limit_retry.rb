# Retries a job when Resend refuses a send with HTTP 429. Resend uses 429 for
# three limits, told apart by the error name:
#
# - rate_limit_exceeded: the per-second limit. Wait for retry-after, else a few seconds.
# - daily_quota_exceeded: resets at midnight UTC. Wait until then.
# - monthly_quota_exceeded: Resend does not document the reset. Retry each
#   midnight UTC, so sends restart soon after an upgrade or the new cycle.
#
# Quota waits get up to 30 minutes of jitter, so the backlog does not all hit
# the per-second limit at midnight. After MAX_ATTEMPTS the job calls
# resend_limit_exhausted, which re-raises by default so the job lands in
# Solid Queue's failed executions.
module ResendLimitRetry
  extend ActiveSupport::Concern

  MAX_ATTEMPTS = 10
  QUOTA_ERRORS = %w[daily_quota_exceeded monthly_quota_exceeded].freeze
  QUOTA_JITTER = 30.minutes

  included do
    rescue_from Resend::Error::RateLimitExceededError do |error|
      if executions < MAX_ATTEMPTS
        wait = ResendLimitRetry.wait_for(error, executions)
        Rails.logger.warn("#{self.class.name} #{job_id}: Resend #{error.name || 'rate limit'} (429), retry in #{wait.to_i}s")
        retry_job(wait: wait, error: error)
      else
        resend_limit_exhausted(error)
      end
    end
  end

  def self.quota_error?(error)
    QUOTA_ERRORS.include?(error.name.to_s)
  end

  def self.wait_for(error, executions, now: Time.current)
    if quota_error?(error)
      (now.utc.tomorrow.beginning_of_day - now) + rand(QUOTA_JITTER.to_i).seconds
    else
      seconds = [ error.retry_after, error.rate_limit_reset ].compact.find(&:positive?) || executions**2
      (seconds + rand(0.0..1.0)).seconds
    end
  end

  private

  def resend_limit_exhausted(error)
    raise error
  end
end
