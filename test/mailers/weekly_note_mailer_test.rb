require "test_helper"

class WeeklyNoteMailerTest < ActionMailer::TestCase
  include MailerAssertions

  setup do
    travel_to Time.find_zone("Eastern Time (US & Canada)").local(2026, 12, 13, 18, 10)
    @pat = create_user(name: "Pat")
    @book = create_club(owner: create_user, title: "Book Club")
    @pat_book = add_member(@book, @pat)
    @book_issue = current_issue_for(@book)
    @book_issue.update_columns(deliver_at: 4.days.from_now)

    @family = create_club(owner: create_user, title: "Family")
    @pat_family = add_member(@family, @pat)
    @family_issue = current_issue_for(@family)
    @family_issue.update_columns(deliver_at: 12.days.from_now)
  end

  teardown { travel_back }

  test "one email with this week, what's still open and last week" do
    sent = @book.issues.create!(title: "Issue #0", open_at: 20.days.ago, deliver_at: 3.days.ago)
    create_answer(@pat_book, sent.issue_questions.first)
    sent.update_columns(sent_at: 3.days.ago)

    message = deliver(WeeklyNoteMailer.weekly_note(@pat))
    assert_equal "Your week in MailPals", message.subject
    assert_equal [ @pat.email ], message.to

    html = assert_premailer_rendered(message)
    this_week = html.at_css("[data-this-week]")
    assert_match "Book Club", this_week.text
    assert_match "Thursday", this_week.text
    assert_match(/\d+ questions? to answer/, this_week.text)
    assert_match "Family", html.at_css("[data-still-open]").text
    assert_match "Issue #0", html.at_css("[data-last-week]").text
    assert html.at_css("[data-last-week] a[href^='http://example.com/clubs/#{@book.id}/issues/#{sent.id}?']")

    answer_links = html.css("a[href^='http://example.com/answer/']").map { |a| a["href"] }.uniq
    resolved = answer_links.map { |href| AnswerLink.resolve(URI(href).path.split("/answer/").last) }
    assert_equal [ @book_issue, @family_issue ].to_set, resolved.map(&:issue).to_set
    assert resolved.all? { |link| link.member.user == @pat }

    text = message.text_part.body.to_s
    assert_match "Book Club", text
    assert_match "Hello Pat", text
  end

  test "answered issues show a check and don't get an answer link" do
    create_answer(@pat_book, question_for(@book_issue))

    html = Nokogiri::HTML(deliver(WeeklyNoteMailer.weekly_note(@pat)).html_part.body.to_s)
    assert_match "✓ answered", html.at_css("[data-this-week]").text
    resolved = html.css("a[href^='http://example.com/answer/']").map { |a| AnswerLink.resolve(URI(a["href"]).path.split("/answer/").last).issue }.uniq
    assert_equal [ @family_issue ], resolved
  end

  test "each open issue can be sat out, and one that is drops from the note" do
    html = Nokogiri::HTML(deliver(WeeklyNoteMailer.weekly_note(@pat)).html_part.body.to_s)
    skips = html.css("a[href^='http://example.com/skip/']")
    assert_equal [ "Sit this one out" ], skips.map(&:text).uniq
    assert_equal [ @book_issue, @family_issue ], skips.map { |a| AnswerLink.resolve(URI(a["href"]).path.delete_prefix("/skip/")).issue }

    IssueSkip.sit_out!(@pat_book, @book_issue)
    html = Nokogiri::HTML(deliver(WeeklyNoteMailer.weekly_note(@pat)).html_part.body.to_s)
    assert_no_match "Book Club", html.text
    assert_match "Family", html.at_css("[data-still-open]").text
  end

  test "never says that a club waits for answers" do
    message = deliver(WeeklyNoteMailer.weekly_note(@pat))
    assert_no_match(/waiting on|waiting for/i, message.html_part.body.to_s)
    assert_equal "Questions are open in Book Club and Family.", assert_preheader(message)
  end

  test "carries a way to turn it off, in the footer and for mail apps" do
    message = deliver(WeeklyNoteMailer.weekly_note(@pat))
    html = Nokogiri::HTML(message.html_part.body.to_s)
    link = html.at_css("[data-email-footer] a[href*='/unsubscribe/weekly/']")
    assert link, "expected a turn-off link"
    assert_equal "turn it off", link.text
    token = URI(link["href"]).path.split("/").last
    assert_equal @pat, User.find_by_token_for(:weekly_note_unsubscribe, token)

    params = ActionMailer::Base.delivery_methods.fetch(:resend).new({}).build_resend_params(WeeklyNoteMailer.weekly_note(@pat).message)
    assert_equal "<#{link["href"]}>", params[:headers]["List-Unsubscribe"]
    assert_equal "List-Unsubscribe=One-Click", params[:headers]["List-Unsubscribe-Post"]
  end

  test "sends nothing when nothing waits" do
    create_answer(@pat_book, question_for(@book_issue))
    create_answer(@pat_family, question_for(@family_issue))

    assert_no_difference("ActionMailer::Base.deliveries.size") { WeeklyNoteMailer.weekly_note(@pat).deliver_now }
  end
end
