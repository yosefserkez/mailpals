require "test_helper"

class ApplicationMailerTest < ActionMailer::TestCase
  # Resend refuses a From whose name holds a < (it reads it as the address), so a club
  # called "Trail Fam <3" couldn't send anything. The sender name drops the characters
  # that confuse address parsers and keeps the rest.
  test "a club's sender name never carries characters that break the From line" do
    {
      "Trail Fam <3" => "Trail Fam 3 via MailPals",
      "The \"Kinder\"" => "The Kinder via MailPals",
      "Smith, Jones; & Co" => "Smith Jones & Co via MailPals",
      "Back\\slash >> club" => "Backslash club via MailPals",
      "Café Club" => "Café Club via MailPals"
    }.each do |title, name|
      from = ApplicationMailer.new.club_from(Club.new(title: title))
      parsed = Mail::Address.new(from)
      assert_equal name, parsed.display_name, title
      assert_equal ApplicationMailer::FROM_ADDRESS, parsed.address, title
      assert_no_match(/[<>"\\,;].*</, from.sub(/<#{Regexp.escape(ApplicationMailer::FROM_ADDRESS)}>\z/, ""), title)
    end
  end

  test "a club name of only odd characters falls back to MailPals" do
    assert_equal "MailPals <#{ApplicationMailer::FROM_ADDRESS}>", ApplicationMailer.new.club_from(Club.new(title: "<<>>"))
  end
end
