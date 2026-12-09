# VAPID keys sign every push. Without both keys, push is off: the toggle stays hidden
# and no push jobs run. Never rotate them: new keys void every existing subscription.
Rails.application.config.x.web_push = ActiveSupport::OrderedOptions.new.tap do |web_push|
  web_push.public_key = ENV["VAPID_PUBLIC_KEY"].presence
  web_push.private_key = ENV["VAPID_PRIVATE_KEY"].presence
  web_push.subject = "https://mailpals.net"
end
