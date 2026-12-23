require "test_helper"

class GroupLetterTest < ActiveSupport::TestCase
  ZONE = "Eastern Time (US & Canada)"

  setup { @alice = users(:alice) }

  test "makes a one-off club with one open issue, two questions and Photo Wall" do
    club = create_letter(owner: @alice, days: 10)

    assert club.one_off?
    assert_equal "A letter for Ruth", club.title
    assert club.is_owner?(@alice)
    issue = club.issues.sole
    assert issue.in_progress?
    assert_equal "Happy birthday", issue.title
    local = issue.deliver_at.in_time_zone(ZONE)
    assert_equal [ Time.current.in_time_zone(ZONE).to_date + 10, 8, 0 ], [ local.to_date, local.hour, local.min ]
    assert_equal %w[questions photo_wall], issue.sections
    assert_equal 2, issue.questions.count
    assert_includes issue.questions.pluck(:prompt), "What's your favorite memory with Ruth?"
  end

  test "every occasion makes a letter whose questions fit the name" do
    GroupLetter::OCCASIONS.each_key do |occasion|
      club = create_letter(occasion: occasion)
      assert_equal 2, club.issues.sole.questions.count
      assert_no_match(/%/, club.issues.sole.questions.pluck(:prompt).join)
    end
  end

  test "a name with a percent sign is only a name" do
    assert create_letter(honoree_name: "100%{x} Ruth").issues.sole.questions.first
  end

  test "goes out 3 to 60 days from now, in the club's zone" do
    today = Time.current.in_time_zone(ZONE).to_date
    { 2 => false, 3 => true, 60 => true, 61 => false }.each do |days, valid|
      assert_equal valid, build(goes_out_on: today + days).valid?, "#{days} days"
    end
    assert_not build(goes_out_on: "not a date").valid?
    assert_not build(goes_out_on: nil).valid?
  end

  test "refuses names that carry links, and strips control characters" do
    assert_not build(honoree_name: "win at evil.com").valid?
    assert_not build(honoree_name: " ").valid?
    assert_not build(honoree_name: "R" * 41).valid?
    assert_equal "Ruth Bcc: x", build(honoree_name: "Ruth\r\nBcc:\u202E x").honoree_name
  end

  test "refuses a bad address, a header injection and the owner's own" do
    assert build(honoree_email: "").valid?
    [ "ruth", "ruth@example.org\nBcc: all@example.org", "a@example.org, b@example.org", "Ruth <ruth@example.org>", " Alice@Example.com " ].each do |email|
      letter = build(honoree_email: email)
      assert_not letter.valid?, email.inspect
      assert letter.errors[:honoree_email].any?, email.inspect
    end
  end

  test "an unknown occasion is refused" do
    assert_not build(occasion: "ransom").valid?
  end

  private

  def build(**attrs)
    GroupLetter.new(owner: @alice, honoree_name: "Ruth", honoree_email: nil, occasion: "birthday", timezone: ZONE,
                    goes_out_on: Time.current.in_time_zone(ZONE).to_date + 10, **attrs)
  end
end
