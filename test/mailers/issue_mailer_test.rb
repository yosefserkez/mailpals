require "test_helper"

class IssueMailerTest < ActionMailer::TestCase
  include MailerAssertions

  setup do
    @club = create_club(owner: users(:alice), title: "Mail Club")
    @alice_member = @club.membership(users(:alice))
    @bob_member = add_member(@club, users(:bob))
    @issue = current_issue_for(@club)
    @question = question_for(@issue)
  end

  test "reply_reminder" do
    message = deliver(IssueMailer.reply_reminder(@bob_member, @issue))
    assert_equal "✏️ Mail Club: #{@issue.title} is open for answers", message.subject
    assert_equal [ "bob@example.com" ], message.to

    html = assert_premailer_rendered(message)
    assert_inlined html, "h1", "font-size"
    assert html.at_css("a[href='http://example.com/clubs/#{@club.id}/issues/#{@issue.id}/reply']"), "expected reply link"
    assert_match "Hello Bob Member", message.html_part.body.to_s
  end

  test "reply_reminder carries an unsubscribe link for the member" do
    message = deliver(IssueMailer.reply_reminder(@bob_member, @issue))
    assert_unsubscribe_link message, @bob_member
  end

  test "deliver_issue carries an unsubscribe link for the member in both parts" do
    message = deliver(IssueMailer.deliver_issue(@bob_member, @issue))
    assert_unsubscribe_link message, @bob_member
  end

  test "deliver_issue includes answers from visible members" do
    create_answer(@bob_member, @question, content: "Bob answered this")
    create_answer(@alice_member, @question, content: "Alice answered too")

    message = deliver(IssueMailer.deliver_issue(@alice_member, @issue))
    assert_equal "📬 Mail Club: Issue #1", message.subject
    assert_equal [ "alice@example.com" ], message.to

    html = assert_premailer_rendered(message)
    assert_equal "Mail Club", html.at_css("h1").text.strip
    assert html.at_css("table.theme--base")
    assert html.at_css("a[href*='/unsubscribe/']"), "expected unsubscribe link"
    body = message.html_part.body.to_s
    assert_match "Bob answered this", body
    assert_match "Alice answered too", body
    assert_match @question.prompt, body

    text = message.text_part.body.to_s
    assert_match "Bob Member: Bob answered this", text
  end

  test "deliver_issue hides answers from hidden members" do
    create_answer(@bob_member, @question, content: "Secret from Bob")
    HiddenMember.create!(hider: @alice_member, hidden: @bob_member)

    message = deliver(IssueMailer.deliver_issue(@alice_member, @issue))
    assert_no_match "Secret from Bob", message.html_part.body.to_s
  end

  test "sends nothing for an inactive club" do
    @club.update_column(:active, false)
    assert_no_emails do
      IssueMailer.reply_reminder(@bob_member, @issue).deliver_now
      IssueMailer.deliver_issue(@bob_member, @issue).deliver_now
    end
  end

  test "sends nothing to a pending member" do
    carol = add_member(@club, users(:carol), active: false)
    assert_no_emails do
      IssueMailer.reply_reminder(carol, @issue).deliver_now
      IssueMailer.deliver_issue(carol, @issue).deliver_now
    end
  end

  test "reply_reminder sends nothing once the member has answered" do
    create_answer(@bob_member, @question)
    assert_nil IssueMailer.reply_reminder(@bob_member, @issue).message.to
  end

  test "reply_reminder ignores a blank saved form" do
    create_answer(@bob_member, @question, content: "")
    assert_equal [ "bob@example.com" ], IssueMailer.reply_reminder(@bob_member, @issue).message.to
  end

  test "links carry an app handoff token only for members who use the app" do
    plain = deliver(IssueMailer.reply_reminder(@bob_member, @issue)).html_part.body.to_s
    assert_no_match(/[?&]h=/, plain)

    users(:bob).opened_app!
    html = deliver(IssueMailer.reply_reminder(@bob_member.reload, @issue)).html_part.body.to_s
    token = html[/reply\?h=([^"&]+)/, 1]
    assert token, "expected the reply link to carry a handoff token"
    assert_equal users(:bob), User.find_by_token_for(:app_handoff, CGI.unescape(token))
  end
end
