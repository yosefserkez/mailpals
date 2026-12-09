# One device that accepted phone nudges. The browser's push service gives the endpoint
# and keys. Turning nudges off on the device deletes the row.
class PushSubscription < ApplicationRecord
  MAX_PER_USER = 10

  # The server POSTs to the endpoint, so only real push services are allowed.
  PUSH_SERVICE_HOSTS = %w[
    fcm.googleapis.com
    android.googleapis.com
    push.apple.com
    push.services.mozilla.com
    notify.windows.com
  ].freeze

  belongs_to :user

  validates :endpoint, :p256dh_key, :auth_key, presence: true
  validates :endpoint, length: { maximum: 2000 }
  validates :p256dh_key, :auth_key, length: { maximum: 255 }
  validate :endpoint_is_a_push_service

  after_create :drop_oldest_over_limit

  def self.enabled?
    config = Rails.application.config.x.web_push
    config.public_key.present? && config.private_key.present?
  end

  def self.public_key
    Rails.application.config.x.web_push.public_key
  end

  def deliver(payload)
    config = Rails.application.config.x.web_push
    WebPush.payload_send(
      message: payload.to_json,
      endpoint: endpoint,
      p256dh: p256dh_key,
      auth: auth_key,
      vapid: { subject: config.subject, public_key: config.public_key, private_key: config.private_key },
      ttl: 1.day.to_i,
      urgency: "normal"
    )
  end

  private

  def endpoint_is_a_push_service
    uri = URI.parse(endpoint.to_s)
    host = uri.host.to_s.downcase
    allowed = uri.is_a?(URI::HTTPS) && PUSH_SERVICE_HOSTS.any? { |h| host == h || host.end_with?(".#{h}") }
    errors.add(:endpoint, "is not a known push service") unless allowed
  rescue URI::InvalidURIError
    errors.add(:endpoint, "is not a known push service")
  end

  def drop_oldest_over_limit
    extra = user.push_subscriptions.order(updated_at: :desc).offset(MAX_PER_USER)
    PushSubscription.where(id: extra.select(:id)).delete_all
  end
end
