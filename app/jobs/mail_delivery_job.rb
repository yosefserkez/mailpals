# Delivers every deliver_later email. Adds a wait-and-retry when Resend refuses
# a send for a rate limit or quota (see ResendLimitRetry). Drops the email when
# a record in its params is gone, such as an invite removed before it went out:
# no retry can send it.
class MailDeliveryJob < ActionMailer::MailDeliveryJob
  include ResendLimitRetry
  discard_on ActiveJob::DeserializationError
end
