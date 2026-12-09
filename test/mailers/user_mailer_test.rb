require "test_helper"

class UserMailerTest < ActionMailer::TestCase
  include MailerAssertions

  setup do
    @alice = users(:alice)
  end

  test "password_reset" do
    message = deliver(UserMailer.with(user: @alice).password_reset)
    assert_equal "Reset your password", message.subject
    assert_equal [ "alice@example.com" ], message.to

    html = assert_premailer_rendered(message)
    assert_inlined html, "h1", "font-size"
    link = html.at_css("a[href*='/identity/password_reset/edit?sid=']")
    assert link, "expected a reset link"
    assert_includes message.text_part.body.to_s, "Reset my password"
  end

  test "email_verification" do
    message = deliver(UserMailer.with(user: @alice).email_verification)
    assert_equal "Verify your email", message.subject
    assert_equal [ "alice@example.com" ], message.to
    html = assert_premailer_rendered(message)
    assert html.at_css("a[href*='/identity/email_verification?sid=']")
  end

  test "invitation_instructions for an unverified invitee" do
    club = create_club(owner: @alice, title: "Invite Club")
    invitee = create_user(name: "New Pal", email: "newpal@example.com", verified: false)
    member = add_member(club, invitee)

    message = deliver(UserMailer.with(inviter: club.membership(@alice), member: member, club: club).invitation_instructions)
    assert_equal "You've been invited to a club on Mailpals", message.subject
    assert_equal [ "newpal@example.com" ], message.to

    html = assert_premailer_rendered(message)
    assert_inlined html, "h1", "font-size"
    link = html.at_css("a[href*='/identity/password_reset/edit?sid=']")
    assert link, "expected set-password link"
    sid = Rack::Utils.parse_query(URI(link["href"]).query)["sid"]
    assert_equal invitee, User.find_by_token_for(:invitation, sid)
    assert html.at_css("a[href*='/unsubscribe/']"), "expected unsubscribe link"
    assert_match "Alice Owner", message.html_part.body.to_s
    assert_match "@alice", message.html_part.body.to_s
  end

  test "invitation_instructions for a verified invitee links to the club" do
    club = create_club(owner: @alice, title: "Invite Club")
    member = add_member(club, users(:bob))
    message = deliver(UserMailer.with(inviter: club.membership(@alice), member: member, club: club).invitation_instructions)
    html = assert_premailer_rendered(message)
    assert html.at_css("a[href='http://example.com/clubs']"), "expected link to the invitation on the clubs page"
  end

  test "invitation_instructions escapes member display names" do
    club = create_club(owner: @alice, title: "Invite Club")
    club.membership(@alice).update_column(:display_name, "<a href='https://evil.example'>Win</a>")
    member = add_member(club, users(:bob), active: false)
    message = deliver(UserMailer.with(inviter: club.membership(@alice), member: member, club: club).invitation_instructions)
    html = Nokogiri::HTML(message.html_part.body.to_s)
    assert_nil html.at_css("a[href='https://evil.example']")
    assert_match "&lt;a href=", message.html_part.body.to_s
  end

  test "platform_updates" do
    message = deliver(UserMailer.platform_updates(@alice, "# Big news\n\nWe shipped **comments**."))
    assert_equal "New Features Available!", message.subject
    assert_equal [ "alice@example.com" ], message.to
    html = assert_premailer_rendered(message)
    assert_equal "Big news", html.at_css(".prose h1").text.strip
    assert_equal "comments", html.at_css(".prose strong").text
  end

  test "deliver_later uses the test adapter" do
    assert_enqueued_emails 1 do
      UserMailer.with(user: @alice).password_reset.deliver_later
    end
    perform_enqueued_jobs
    assert_equal [ "alice@example.com" ], ActionMailer::Base.deliveries.last.to
  end
end
