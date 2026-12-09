require "test_helper"

class SentEmailClickTest < ActiveSupport::TestCase
  setup do
    @email = SentEmail.create!(mailer: "IssueMailer", to: "a@example.com", click_token: "tok123", created_at: 10.minutes.ago)
  end

  test "records the first click only" do
    first = 2.minutes.ago
    assert_equal 1, SentEmail.record_click("tok123", at: first)
    assert_equal 0, SentEmail.record_click("tok123")
    assert_in_delta first, @email.reload.clicked_at, 1
  end

  test "ignores clicks in the first minute after sending (mail scanners)" do
    @email.update!(created_at: 20.seconds.ago)
    assert_equal 0, SentEmail.record_click("tok123")
    assert_nil @email.reload.clicked_at
  end

  test "ignores blank and unknown tokens" do
    assert_equal 0, SentEmail.record_click("")
    assert_equal 0, SentEmail.record_click("nope")
  end
end
