require "test_helper"

class LetterMailerTest < ActionMailer::TestCase
  include MailerAssertions

  setup do
    @club = create_letter(owner: users(:alice))
    @alice = @club.membership(users(:alice))
    @bob = add_member(@club, users(:bob))
    @issue = @club.issues.sole
    create_answer(@alice, question_for(@issue), content: "The lemon cake")
    create_answer(@bob, question_for(@issue), content: "She taught me chess")
  end

  test "the letter carries every answer and says who set it up" do
    message = deliver(LetterMailer.letter(@issue))
    html = assert_premailer_rendered(message)

    assert_equal [ "ruth@example.org" ], message.to
    assert_equal "Alice and friends via MailPals", message[:from].display_names.sole
    assert_equal [ "alice@example.com" ], message.reply_to
    assert_equal "A letter for Ruth from Alice and friends", message.subject
    assert_includes html.text, "The lemon cake"
    assert_includes html.text, "She taught me chess"
    assert_includes html.text, "Alice Owner"
    assert_includes html.text, "nothing to unsubscribe from"
  end

  test "no links into the club, and no tokens, even when the owner uses the app" do
    users(:alice).update!(app_last_opened_at: Time.current)
    @bob.answers.first.update!(content: "See https://evil.example/login\n<a href=\"https://evil.example\">click</a>")
    [ LetterMailer.letter(@issue), LetterMailer.to_pass_on(@alice, @issue, :no_address) ].each do |mail|
      message = deliver(mail)
      html = Nokogiri::HTML(message.html_part.body.to_s)
      assert_equal [ "http://example.com/" ], html.css("a[href^=http]").map { |link| link["href"] }.uniq
      [ message.html_part, message.text_part ].each do |part|
        assert_no_match(%r{/clubs|/answer/|/unsubscribe/|[?&][eh]=}, part.body.to_s)
      end
      assert_includes html.text, "https://evil.example/login", "the address shows as it is"
    end
  end

  test "photos and captions show, from links that open without signing in" do
    answer = Answer.new(member: @bob, issue_question: @issue.issue_questions.find_by!(section: "photo_wall"))
    answer.images.attach(io: File.open(Rails.root.join("public/icon.png")), filename: "ruth.png", content_type: "image/png")
    answer.save!
    answer.update!(photo_captions: { answer.images.first.blob_id.to_s => "Ruth in 1974" })

    html = Nokogiri::HTML(deliver(LetterMailer.letter(@issue)).html_part.body.to_s)
    photo = html.at_css("img[alt='Photo from Bob Member']")
    assert_match %r{\Ahttp://example.com/rails/active_storage/}, photo["src"]
    assert_includes html.text, "Ruth in 1974"
    assert_includes html.text, "with 1 photo"
  end

  test "the honoree reads someone the owner hid" do
    @alice.update!(hidden_member_ids: [ @bob.id ])
    assert_includes deliver(LetterMailer.letter(@issue)).html_part.body.to_s, "She taught me chess"
  end

  test "names can't break out of the headers" do
    @alice.update_column(:display_name, "Al\r\nBcc: all@example.org <\"x")
    @club.update_column(:honoree_name, "Ruth\r\nBcc: all@example.org")
    message = deliver(LetterMailer.letter(@issue))
    assert_equal [ "ruth@example.org" ], message.destinations
    assert_no_match(/^Bcc:/i, message.header.to_s)
    assert_equal [ "mail@mail.mailpals.net" ], message.from
  end

  test "the newsletter for members has no past or next issue" do
    message = deliver(IssueMailer.deliver_issue(@bob, @issue))
    html = assert_premailer_rendered(message)
    assert_equal "A letter for Ruth: here's what everyone wrote", message.subject
    assert_empty html.css("[data-scrapbook-link], [data-next-issue]")
  end

  test "reminders and invitations say where the words go" do
    pending = add_member(@club, users(:carol), active: false)
    invite = deliver(UserMailer.with(inviter: @alice, member: pending, club: @club).invitation_instructions)
    assert_match "goes to Ruth", invite.html_part.body.to_s
    pending.accept_invitation
    assert_match "goes to Ruth", deliver(IssueMailer.reply_reminder(pending, @issue)).html_part.body.to_s
  end
end
