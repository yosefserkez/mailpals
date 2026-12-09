# Push is off unless both VAPID keys are set. Tests turn it on for a block.
# Each test starts with push off, even when .env holds real VAPID keys.
module WebPushTestHelper
  def self.included(base)
    base.setup do
      config = Rails.application.config.x.web_push
      config.public_key = config.private_key = nil
    end
  end

  def with_web_push
    config = Rails.application.config.x.web_push
    original = [ config.public_key, config.private_key ]
    keys = (@vapid_keys ||= WebPush.generate_key)
    config.public_key = keys.public_key
    config.private_key = keys.private_key
    yield
  ensure
    config.public_key, config.private_key = original
  end

  def subscribe_device(user, endpoint: "https://fcm.googleapis.com/fcm/send/#{SecureRandom.hex(8)}")
    user.push_subscriptions.create!(endpoint: endpoint, p256dh_key: "p256dh-key", auth_key: "auth-key")
  end
end
