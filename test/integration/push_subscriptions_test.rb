require "test_helper"

class PushSubscriptionsTest < ActionDispatch::IntegrationTest
  ENDPOINT = "https://fcm.googleapis.com/fcm/send/device-1".freeze

  def subscribe(endpoint: ENDPOINT)
    post push_subscription_path, as: :json,
         params: { push_subscription: { endpoint: endpoint, keys: { p256dh: "p256dh", auth: "auth" } } }
  end

  test "needs a signed-in user" do
    subscribe
    assert_redirected_to sign_in_path
    assert_equal 0, PushSubscription.count
  end

  test "saves a device once, however often the page syncs it" do
    sign_in_as users(:alice)
    2.times { subscribe }
    assert_response :created
    assert_equal [ ENDPOINT ], users(:alice).push_subscriptions.pluck(:endpoint)
  end

  test "moves a device to the account now signed in" do
    sign_in_as users(:alice)
    subscribe
    reset!
    sign_in_as users(:bob)
    subscribe

    assert_equal 0, users(:alice).push_subscriptions.count
    assert_equal 1, users(:bob).push_subscriptions.count
  end

  test "refuses endpoints that are not push services" do
    sign_in_as users(:alice)
    subscribe(endpoint: "https://169.254.169.254/latest/meta-data")
    assert_response :unprocessable_entity
    assert_equal 0, PushSubscription.count
  end

  test "turning nudges off removes only your own device" do
    subscribe_device(users(:bob), endpoint: ENDPOINT)
    sign_in_as users(:alice)
    delete push_subscription_path, params: { endpoint: ENDPOINT }, as: :json
    assert_response :no_content
    assert_equal 1, PushSubscription.count

    subscribe(endpoint: "https://fcm.googleapis.com/fcm/send/alice")
    delete push_subscription_path, params: { endpoint: "https://fcm.googleapis.com/fcm/send/alice" }, as: :json
    assert_equal 0, users(:alice).push_subscriptions.count
  end
end
