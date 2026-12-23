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
    assert_equal "Mail Club: new questions are open", message.subject
    assert_equal [ "bob@example.com" ], message.to

    html = assert_premailer_rendered(message)
    assert_inlined html, "h1", "font-size"
    link = html.at_css("a[href^='http://example.com/answer/']")
    assert link, "expected a no-sign-in answer link"
    resolved = AnswerLink.resolve(URI(link["href"]).path.split("/answer/").last)
    assert_equal [ @bob_member, @issue ], [ resolved.member, resolved.issue ]
    assert html.at_css("a[href*='/unsubscribe/']"), "expected unsubscribe link"
    assert_match "Hello Bob Member", message.html_part.body.to_s
  end

  test "reply_reminder carries an unsubscribe link for the member" do
    message = deliver(IssueMailer.reply_reminder(@bob_member, @issue))
    assert_unsubscribe_link message, @bob_member
  end

  test "the newsletter invites readers to start their own club, in both parts" do
    message = deliver(IssueMailer.deliver_issue(@bob_member, @issue))
    assert_match(%r{href="[^"]*/clubs/new[^"]*"[^>]*>Start your own club}, message.html_part.body.to_s)
    assert_match(%r{Start your own club: \S*/clubs/new}, message.text_part.body.to_s)
  end

  test "deliver_issue carries an unsubscribe link for the member in both parts" do
    message = deliver(IssueMailer.deliver_issue(@bob_member, @issue))
    assert_unsubscribe_link message, @bob_member
  end

  test "reply_reminder asks the first question only, and mentions the rest in one line" do
    @issue.questions.each_with_index { |question, i| question.update_column(:prompt, "Prompt number #{i}?") }
    html = Nokogiri::HTML(deliver(IssueMailer.reply_reminder(@bob_member, @issue)).html_part.body.to_s)

    assert_match "Prompt number 0?", html.at_css("body").text
    assert_no_match(/Prompt number [1-9]/, html.at_css("body").text)
    assert_match "One line is plenty.", html.text
    assert_equal "And a few more, if you're in the mood.", html.at_css("[data-more-questions]").text.strip
    assert_equal 1, html.css("[data-email-button]").size
  end

  test "reply_reminder with one question doesn't mention more" do
    @issue.issue_questions.where.not(id: @question.id).destroy_all
    html = Nokogiri::HTML(deliver(IssueMailer.reply_reminder(@bob_member, @issue)).html_part.body.to_s)
    assert_match @question.prompt, html.text
    assert_nil html.at_css("[data-more-questions]")
  end

  test "reply_reminder offers to sit this one out, first and last" do
    [ false, true ].each do |final|
      message = deliver(IssueMailer.reply_reminder(@bob_member, @issue, final: final))
      link = Nokogiri::HTML(message.html_part.body.to_s).at_css("a[href^='http://example.com/skip/']")
      assert_equal "Sit this one out", link.text
      resolved = AnswerLink.resolve(URI(link["href"]).path.delete_prefix("/skip/"))
      assert_equal [ @bob_member, @issue ], [ resolved.member, resolved.issue ]
      assert_match "/skip/", message.text_part.body.to_s
    end
  end

  test "a reminder already queued sends nothing once the member sits out" do
    mail = IssueMailer.reply_reminder(@bob_member, @issue)
    IssueSkip.sit_out!(@bob_member, @issue)
    assert_no_emails { mail.deliver_now }
  end

  test "deliver_issue doesn't bring up a next issue the member sits out" do
    next_issue.update_columns(open_at: 1.hour.ago)
    IssueSkip.sit_out!(@bob_member, next_issue)

    message = deliver(IssueMailer.deliver_issue(@bob_member, @issue))
    assert_nil Nokogiri::HTML(message.html_part.body.to_s).at_css("[data-next-issue]")
    assert_no_match "Answer now", message.text_part.body.to_s
  end

  test "reply_reminder names who answered, with no count and no non-answerers" do
    carol = add_member(@club, users(:carol))
    dan = add_member(@club, create_user(name: "Dan Quiet"))
    create_answer(@alice_member, @question, content: "Alice was here")
    create_answer(carol, @question, content: "Carol too")

    body = deliver(IssueMailer.reply_reminder(@bob_member, @issue)).html_part.body.to_s
    names_line = Nokogiri::HTML(body).at_css("[data-answered]").text
    assert_match @alice_member.display_name, names_line
    assert_match carol.display_name, names_line
    assert_no_match(/\d/, names_line)
    assert_no_match dan.display_name, body
    assert_no_match @bob_member.display_name, names_line
  end

  test "reply_reminder names every answerer" do
    others = 4.times.map { |i| add_member(@club, create_user(name: "Pal #{%w[One Two Three Four][i]}")) }
    (others + [ @alice_member ]).each { |m| create_answer(m, @question, content: "hi") }

    names_line = Nokogiri::HTML(deliver(IssueMailer.reply_reminder(@bob_member, @issue)).html_part.body.to_s).at_css("[data-answered]").text
    others.each { |m| assert_match m.display_name, names_line }
    assert_match @alice_member.display_name, names_line
  end

  test "reply_reminder leaves out members the recipient hides" do
    create_answer(@alice_member, @question, content: "Hidden answer")
    HiddenMember.create!(hider: @bob_member, hidden: @alice_member)

    html = Nokogiri::HTML(deliver(IssueMailer.reply_reminder(@bob_member, @issue)).html_part.body.to_s)
    assert_nil html.at_css("[data-answered]")
  end

  test "reply_reminder has no names line when nobody answered or answers are blank" do
    create_answer(@alice_member, @question, content: "")
    html = Nokogiri::HTML(deliver(IssueMailer.reply_reminder(@bob_member, @issue)).html_part.body.to_s)
    assert_nil html.at_css("[data-answered]")
  end

  test "reply_reminder leaves admin-only sections out for plain members" do
    admin_section = Club.admin_only_sections.first || skip("no admin-only sections")
    title = I18n.t("clubs.sections.#{admin_section}.title")

    @issue.issue_questions.where.not(section: [ admin_section.to_s, "photo_wall" ]).destroy_all
    @issue.update!(sections: [ admin_section.to_s, "photo_wall" ])

    assert_no_match title, deliver(IssueMailer.reply_reminder(@bob_member, @issue)).html_part.body.to_s
    assert_match title, deliver(IssueMailer.reply_reminder(@alice_member, @issue)).html_part.body.to_s
  end

  test "the final reminder says when it goes out, and doesn't call itself the last reminder" do
    message = deliver(IssueMailer.reply_reminder(@bob_member, @issue, final: true))
    assert_equal "Mail Club: last day to answer", message.subject
    assert_match "goes out tomorrow", message.html_part.body.to_s
    assert_no_match(/last reminder/i, message.html_part.body.to_s)
  end

  test "a newsletter with a custom title keeps it in the subject" do
    @issue.update_column(:title, "Summer Special")
    create_answer(@bob_member, @question, content: "Bob answered this")
    subject = deliver(IssueMailer.deliver_issue(@alice_member, @issue)).subject
    assert subject.start_with?("Mail Club: Summer Special"), subject
  end

  test "deliver_issue includes answers from visible members" do
    create_answer(@bob_member, @question, content: "Bob answered this")
    create_answer(@alice_member, @question, content: "Alice answered too")

    @issue.issue_questions.where(section: "questions").order(:id).first.update_column(:prompt, "What made you laugh this week?")
    message = deliver(IssueMailer.deliver_issue(@alice_member, @issue))
    # Several newsletters land at once: the sender is the club, the subject its number and
    # first question, the preview who wrote in.
    assert_equal "Mail Club #1: What made you laugh this week?", message.subject
    assert_equal "Mail Club via MailPals", message[:from].display_names.first
    assert_equal [ "mail@mail.mailpals.net" ], message.from
    assert_match(/\AAnswers from (Bob Member and Alice Owner|Alice Owner and Bob Member)\./, assert_preheader(message))
    assert_equal [ "alice@example.com" ], message.to

    html = assert_premailer_rendered(message)
    assert_equal "Mail Club", html.at_css("h1").text.strip
    assert html.at_css("[data-masthead]")
    assert html.at_css("[data-read-online] a[href*='/clubs/#{@club.id}/issues/#{@issue.id}']"), "expected Read it on MailPals near the top"
    assert html.at_css("a[href*='/unsubscribe/']"), "expected unsubscribe link"
    body = message.html_part.body.to_s
    assert_match "Bob answered this", body
    assert_match "Alice answered too", body
    assert_match @question.reload.prompt, body

    text = message.text_part.body.to_s
    assert_match "Bob Member: Bob answered this", text
  end

  test "deliver_issue carries club records and a way back to past issues" do
    create_answer(@bob_member, @question, content: "Bob answered this")
    @issue.update_column(:sent_at, Time.current)

    message = deliver(IssueMailer.deliver_issue(@alice_member, @issue))
    html = assert_premailer_rendered(message)
    records = html.at_css("[data-club-records]")
    assert records, "expected club records"
    assert_match "Most answers: Bob Member (1 answer)", records.text.squish
    assert html.at_css("a[href*='/clubs/#{@club.id}/issues?'][href$='#past-issues']"), "expected a link to past issues"
    assert_match "Most answers: Bob Member (1 answer)", message.text_part.body.to_s
  end

  test "deliver_issue leaves club records out when the club turned them off" do
    create_answer(@bob_member, @question, content: "Bob answered this")
    @issue.update_column(:sent_at, Time.current)
    @club.update!(show_stats: false)

    message = deliver(IssueMailer.deliver_issue(@alice_member, @issue))
    assert_nil assert_premailer_rendered(message).at_css("[data-club-records]")
    assert_no_match "Most answers", message.text_part.body.to_s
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

  def next_issue
    @club.issues.unsent.where.not(id: @issue.id).order(:deliver_at).first
  end

  test "deliver_issue shows the next issue's questions and an answer link when it is open" do
    upcoming = next_issue
    upcoming.update_columns(open_at: 1.hour.ago)

    message = deliver(IssueMailer.deliver_issue(@bob_member, @issue))
    html = Nokogiri::HTML(message.html_part.body.to_s)
    block = html.at_css("[data-next-issue]")
    assert block, "expected a next-issue block"
    upcoming.questions.each { |q| assert_includes block.text, q.prompt }

    link = block.at_css("a[href^='http://example.com/answer/']")
    assert link, "expected an answer link for the next issue"
    resolved = AnswerLink.resolve(URI(link["href"]).path.split("/answer/").last)
    assert_equal [ @bob_member, upcoming ], [ resolved.member, resolved.issue ]

    text = message.text_part.body.to_s
    upcoming.questions.each { |q| assert_includes text, q.prompt }
  end

  test "deliver_issue shows the next questions and open date, with no link, before it opens" do
    upcoming = next_issue
    upcoming.update_columns(open_at: 3.weeks.from_now)

    message = deliver(IssueMailer.deliver_issue(@bob_member, @issue))
    block = Nokogiri::HTML(message.html_part.body.to_s).at_css("[data-next-issue]")
    upcoming.questions.each { |q| assert_includes block.text, q.prompt }
    assert_nil block.at_css("a[href*='/answer/']")
    opens = upcoming.open_at.in_time_zone(@bob_member.user.timezone).strftime("%B %-d")
    assert_includes block.text, opens
    upcoming.questions.each { |q| assert_includes message.text_part.body.to_s, q.prompt }
  end

  test "deliver_issue has no next-issue block when no issue follows" do
    next_issue.destroy!
    html = Nokogiri::HTML(deliver(IssueMailer.deliver_issue(@bob_member, @issue)).html_part.body.to_s)
    assert_nil html.at_css("[data-next-issue]")
  end

  test "deliver_issue keeps every active member in Made by" do
    create_answer(@alice_member, @question, content: "Only Alice answered")
    html = Nokogiri::HTML(deliver(IssueMailer.deliver_issue(@alice_member, @issue)).html_part.body.to_s)
    made_by = html.at_css("[data-made-by]")
    assert_includes made_by.text, @bob_member.display_name
    # Who wrote is in bold, first; who didn't is still there, plain.
    assert_equal [ @alice_member.display_name ], made_by.css("strong[data-wrote]").map { it.text.strip }
    assert_match(/\AMade by #{@alice_member.display_name}/, made_by.text.strip)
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
    token = html[%r{/answer/[^"?]+\?(?:[^"]*?&(?:amp;)?)?h=([^"&]+)}, 1]
    assert token, "expected the answer link to carry a handoff token"
    assert_equal users(:bob), User.find_by_token_for(:app_handoff, CGI.unescape(token))
  end

  test "reply_reminder gives the deadline in the member's own time zone" do
    @club.update!(timezone: "Pacific Time (US & Canada)")
    users(:bob).update!(timezone: "Tokyo")
    travel_to Time.utc(2026, 12, 16, 12, 0)
    @issue.update_columns(open_at: Time.utc(2026, 12, 11), deliver_at: Time.utc(2026, 12, 18, 17, 0))

    html = Nokogiri::HTML(deliver(IssueMailer.reply_reminder(@bob_member, @issue)).html_part.body.to_s)
    assert_equal "Saturday, December 19 at 1:59 AM JST", html.at_css("[data-deadline]").text.strip
  end

  test "reply_reminder falls back to the club's time zone when the member never set one" do
    @club.update!(timezone: "Pacific Time (US & Canada)")
    users(:bob).update!(timezone: "UTC")
    travel_to Time.utc(2026, 12, 16, 12, 0)
    @issue.update_columns(open_at: Time.utc(2026, 12, 11), deliver_at: Time.utc(2026, 12, 18, 17, 0))

    message = deliver(IssueMailer.reply_reminder(@bob_member, @issue))
    html = Nokogiri::HTML(message.html_part.body.to_s)
    assert_equal "Friday, December 18 at 8:59 AM PST", html.at_css("[data-deadline]").text.strip
    assert_no_match "UTC", message.html_part.body.to_s
  end

  test "reply_reminder leads with a big answer button and keeps leaving the club in the small print" do
    html = Nokogiri::HTML(deliver(IssueMailer.reply_reminder(@bob_member, @issue)).html_part.body.to_s)

    button = html.at_css("[data-email-button] a")
    assert_equal "Answer now", button.text.strip
    assert_match %r{/answer/}, button["href"]
    assert_includes button["style"], "font-weight: 700"

    leave = html.at_css("[data-email-footer] a[href*='/unsubscribe/']")
    assert leave, "expected the leave link in the footer"
    assert_includes leave["style"], "#6a645a"
    assert_empty html.css("[data-email-footer] [data-email-button]")
  end

  test "member emails stack in one column, with no flexbox for Gmail to break" do
    [ IssueMailer.reply_reminder(@bob_member, @issue), IssueMailer.deliver_issue(@bob_member, @issue) ].each do |mail|
      html = Nokogiri::HTML(deliver(mail).html_part.body.to_s)
      assert_no_match(/display:\s*flex/, html.at_css("body")["style"].to_s)
      assert html.at_css("[data-email-footer]"), "expected the shared footer"
    end
  end
end
