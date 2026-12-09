require "test_helper"

class PushDeliveryJobTest < ActiveJob::TestCase
  setup do
    @user = users(:bob)
    @club = create_club(owner: users(:alice))
    add_member(@club, @user)
    @payload = { web_push: 8030, notification: { title: "📬 Book Club", body: "Here", navigate: "http://example.com/clubs", tag: "t" } }
  end

  def response(code)
    Struct.new(:code, :body).new(code.to_s, "")
  end

  test "sends to every device with the badge count" do
    sent = []
    2.times { subscribe_device(@user) }
    with_web_push do
      stub_method(WebPush, :payload_send, ->(**args) { sent << args }) do
        PushDeliveryJob.perform_now(@user, @payload)
      end
    end

    assert_equal 2, sent.size
    message = JSON.parse(sent.first[:message])
    assert_equal 8030, message["web_push"]
    assert_equal "📬 Book Club", message.dig("notification", "title")
    assert_equal "1", message.dig("notification", "app_badge"), "the open issue waits for Bob's answer"
  end

  test "drops a device the push service says is gone and keeps going" do
    gone = subscribe_device(@user)
    kept = subscribe_device(@user)
    calls = 0
    with_web_push do
      stub_method(WebPush, :payload_send, ->(**args) {
        calls += 1
        raise WebPush::ExpiredSubscription.new(response(410), "fcm.googleapis.com") if args[:endpoint] == gone.endpoint
      }) do
        PushDeliveryJob.perform_now(@user, @payload)
      end
    end

    assert_equal 2, calls
    assert_not PushSubscription.exists?(gone.id)
    assert PushSubscription.exists?(kept.id)
  end

  test "keeps a device after a temporary failure" do
    device = subscribe_device(@user)
    with_web_push do
      stub_method(WebPush, :payload_send, ->(**) { raise WebPush::TooManyRequests.new(response(429), "fcm.googleapis.com") }) do
        assert_nothing_raised { PushDeliveryJob.perform_now(@user, @payload) }
      end
    end
    assert PushSubscription.exists?(device.id)
  end
end
