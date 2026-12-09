require "test_helper"

class PushSubscriptionTest < ActiveSupport::TestCase
  setup { @user = users(:alice) }

  def build(endpoint)
    @user.push_subscriptions.build(endpoint: endpoint, p256dh_key: "k", auth_key: "a")
  end

  test "accepts the big push services" do
    %w[
      https://fcm.googleapis.com/fcm/send/abc
      https://web.push.apple.com/QGx
      https://updates.push.services.mozilla.com/wpush/v2/abc
      https://wns2-par02p.notify.windows.com/w/?token=abc
    ].each { |endpoint| assert build(endpoint).valid?, endpoint }
  end

  test "rejects other hosts, look-alikes and plain http" do
    %w[
      https://example.com/push
      https://evilfcm.googleapis.com.example.com/x
      https://notpush.apple.com.evil.net/x
      http://fcm.googleapis.com/fcm/send/abc
      not-a-url
    ].each { |endpoint| assert_not build(endpoint).valid?, endpoint }
  end

  test "keeps the newest devices per user" do
    (PushSubscription::MAX_PER_USER + 2).times { |i| travel(i.minutes) { subscribe_device(@user) } }
    assert_equal PushSubscription::MAX_PER_USER, @user.push_subscriptions.count
  end

  test "is off without VAPID keys" do
    assert_not PushSubscription.enabled?
    with_web_push { assert PushSubscription.enabled? }
  end
end
