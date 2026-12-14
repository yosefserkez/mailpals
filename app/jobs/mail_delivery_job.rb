# Delivers every deliver_later email. Waits and retries when every mail provider
# refused the send for a limit or a quota (see MailLimitRetry). Drops the email when
# a record in its params is gone, such as an invite removed before it went out:
# no retry can send it.
class MailDeliveryJob < ActionMailer::MailDeliveryJob
  include MailLimitRetry
  discard_on ActiveJob::DeserializationError
end
