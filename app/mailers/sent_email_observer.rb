# Records every delivered email in sent_emails, one row per recipient.
# Mailer, action, user and broadcast come from the internal headers that
# ApplicationMailer sets. The provider that sent it sets message_id to its own email
# ID, and FailoverDelivery names the provider (X-Mailpals-Provider).
class SentEmailObserver
  def self.delivered_email(message)
    attributes = {
      mailer: header(message, ApplicationMailer::MAILER_HEADER) || "Unknown",
      action: header(message, ApplicationMailer::ACTION_HEADER),
      subject: message.subject,
      user_id: header(message, ApplicationMailer::USER_HEADER),
      broadcast_id: header(message, ApplicationMailer::BROADCAST_HEADER),
      message_id: message.message_id,
      provider: header(message, MailProviders::FailoverDelivery::PROVIDER_HEADER),
      click_token: header(message, ApplicationMailer::CLICK_HEADER)
    }
    Array(message.to).each { |to| SentEmail.create!(attributes.merge(to: to)) }
  rescue StandardError => e
    # Logging must never break delivery.
    Rails.logger.error("SentEmailObserver failed: #{e.class}: #{e.message}")
  end

  def self.header(message, name)
    message[name]&.value.presence
  end
  private_class_method :header
end
