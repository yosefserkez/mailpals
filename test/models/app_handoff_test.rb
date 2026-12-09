require "test_helper"

class AppHandoffTest < ActiveSupport::TestCase
  setup { @user = users(:bob) }

  test "a recorded page is claimed once" do
    assert AppHandoff.record(@user, "/clubs/1/issues/2/reply")
    assert_equal "/clubs/1/issues/2/reply", AppHandoff.claim(@user)
    assert_nil AppHandoff.claim(@user)
  end

  test "a handoff expires" do
    AppHandoff.record(@user, "/clubs")
    travel(AppHandoff::TTL + 1.minute) { assert_nil AppHandoff.claim(@user) }
  end

  test "only paths on this site" do
    [ "//evil.com/x", "https://evil.com", "javascript:alert(1)", "clubs", "/\\evil.com", nil, "/#{'a' * 2_001}" ].each do |path|
      assert_not AppHandoff.record(@user, path), path.inspect
    end
  end
end
