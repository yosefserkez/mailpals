# Sends through Resend (free plan: 100 a day, 3,000 a month). Resend uses 429 for three
# limits, told apart by the error name:
#
# - rate_limit_exceeded: the per-second limit. Wait for retry-after.
# - daily_quota_exceeded: resets at midnight UTC.
# - monthly_quota_exceeded: Resend does not document the reset. Try again each
#   midnight UTC, so sends restart soon after an upgrade or the new cycle.
#
# A 4xx means Resend sent nothing, so the next provider may try. A 5xx or an unexpected
# response may mean it did, so it is raised as is.
class MailProviders::ResendProvider
  QUOTA_ERRORS = %w[daily_quota_exceeded monthly_quota_exceeded].freeze

  def name
    "resend"
  end

  def accepts?(_mail)
    true
  end

  def deliver(mail)
    InternalHeaderFilteringResendMailer.new({}).deliver!(mail)
  rescue ::Resend::Error::RateLimitExceededError => error
    raise limit_refusal(error)
  rescue ::Resend::Error::InvalidRequestError, ::Resend::Error::NotFoundError, ::Resend::Error::ClientError => error
    raise MailProviders::Refused.new(error.message, provider: name, kind: :rejected)
  rescue *MailProviders::CONNECTION_ERRORS => error
    raise MailProviders::Refused.new("#{error.class}: #{error.message}", provider: name, kind: :unavailable,
                                     retry_at: MailProviders::UNAVAILABLE_WAIT.from_now)
  end

  private

  def limit_refusal(error)
    if QUOTA_ERRORS.include?(error.name.to_s)
      MailProviders::Refused.new(error.message, provider: name, kind: :quota, retry_at: MailProviders.next_midnight_utc)
    else
      seconds = [ error.retry_after, error.rate_limit_reset ].compact.find(&:positive?)
      MailProviders::Refused.new(error.message, provider: name, kind: :rate, retry_at: seconds&.seconds&.from_now)
    end
  end
end
