require "test_helper"

class SafeTextValidatorTest < ActiveSupport::TestCase
  test "rejects links, domains, emails and phone numbers" do
    [
      "Visit https://evil.example now",
      "http://x.y",
      "go to www.poshmark-ship.net",
      "poshmark-ship.help/track",
      "Poshmark.com shipping notice",
      "write to scam@example.org",
      "Call (555) 123-4567",
      "Call 555.123.4567",
      "Text +44 20 7946 0958"
    ].each do |text|
      assert SafeTextValidator.unsafe?(text), "expected #{text.inspect} to be rejected"
    end
  end

  test "allows ordinary club and person names" do
    [ "Book Club", "Alice's Club", "Issue #12", "St. Louis Readers", "Class of 2024-2025", "Mr.Smith fans", "Zoë Ångström" ].each do |text|
      assert_not SafeTextValidator.unsafe?(text), "expected #{text.inspect} to be allowed"
    end
  end

  test "adds an error to the attribute" do
    club = Club.new(title: "Claim at evil.com/prize")
    assert_not club.valid?
    assert_includes club.errors[:title], "can't contain links, email addresses or phone numbers"
  end
end
