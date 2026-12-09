# Delivers every deliver_later email. Adds a wait-and-retry when Resend refuses
# a send for a rate limit or quota (see ResendLimitRetry).
class MailDeliveryJob < ActionMailer::MailDeliveryJob
  include ResendLimitRetry
end
