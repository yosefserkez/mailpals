require "test_helper"

class ClubActivityMailerTest < ActionMailer::TestCase
  include MailerAssertions

  setup do
    @club = create_club(owner: users(:alice), title: "Book Club")
    @owner = @club.membership(users(:alice))
    @bob = add_member(@club, users(:bob))
    @issue = current_issue_for(@club)
    @next_issue = @club.issues.unsent.order(:deliver_at).second
  end

  test "quiet issue notice to a member links the next issue and counts down" do
    message = deliver(ClubActivityMailer.quiet_issue(@bob, @issue, @next_issue, 2))
    assert_equal [ "bob@example.com" ], message.to
    assert_match "Book Club", message.subject
    assert_match "crickets", message.subject.downcase

    html = assert_premailer_rendered(message)
    assert html.at_css("a[href^='http://example.com/clubs/#{@club.id}/issues/#{@next_issue.id}/reply?e=']"), "expected next-issue reply link"
    assert html.at_css("a[href*='/unsubscribe/']"), "expected unsubscribe link"
    body = message.html_part.body.to_s
    assert_match "next 2 issues", body
    assert_no_match "/edit", body, "plain members get no settings link"
  end

  test "quiet issue notice to the owner adds the fixes block" do
    message = deliver(ClubActivityMailer.quiet_issue(@owner, @issue, @next_issue, 2))
    html = assert_premailer_rendered(message)
    assert html.at_css("a[href^='http://example.com/clubs/#{@club.id}/edit?e=']"), "expected club settings link"
  end

  test "the last quiet issue before a pause is a last call" do
    message = deliver(ClubActivityMailer.quiet_issue(@bob, @issue, @next_issue, 1))
    assert_match "last call", message.subject.downcase
  end

  test "napping email renders for a paused club and carries a wake-up link" do
    @club.pause_for_inactivity!
    message = deliver(ClubActivityMailer.napping(@bob.reload))
    assert_equal [ "bob@example.com" ], message.to
    assert_match "nap", message.subject.downcase

    html = assert_premailer_rendered(message)
    assert html.at_css("a[href*='/wake/']"), "expected wake-up link"
  end

  test "woken note names who woke the club" do
    message = deliver(ClubActivityMailer.woken(@owner, @bob))
    assert_equal [ "alice@example.com" ], message.to
    assert_match @bob.display_name, message.html_part.body.to_s
  end

  test "sends nothing to a member who left the club" do
    @bob.destroy
    assert_no_difference "ActionMailer::Base.deliveries.size" do
      ClubActivityMailer.quiet_issue(@bob, @issue, @next_issue, 2).deliver_now
    end
  end

  test "sends nothing to a pending member" do
    pending = add_member(@club, users(:carol), active: false)
    @club.pause_for_inactivity!
    assert_no_difference "ActionMailer::Base.deliveries.size" do
      ClubActivityMailer.napping(pending.reload).deliver_now
    end
  end
end
