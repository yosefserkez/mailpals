require "test_helper"

class CommentMailerTest < ActionMailer::TestCase
  include MailerAssertions

  setup do
    @club = create_club(owner: users(:alice), title: "Comment Club")
    @alice_member = @club.membership(users(:alice))
    @bob_member = add_member(@club, users(:bob))
    @issue = current_issue_for(@club)
    @answer = create_answer(@bob_member, question_for(@issue), content: "Bob's answer")
  end

  test "new_comment_notification goes to the answer author" do
    comment = create_comment(@alice_member, @answer, content: "Great point")
    message = deliver(CommentMailer.new_comment_notification(comment))
    assert_equal "Comment Club: #{@alice_member.display_name} commented on your answer", message.subject
    assert_equal "Comment Club via MailPals", message[:from].display_names.first
    assert_equal [ "bob@example.com" ], message.to

    html = assert_premailer_rendered(message)
    assert html.at_css("[data-masthead]")
    assert html.at_css("a[href*='/clubs/#{@club.id}/issues/#{@issue.id}?answer=#{@answer.id}']"), "expected conversation link"
    body = message.html_part.body.to_s
    assert_match "Great point", body
    assert_match "Alice Owner", body
  end

  test "new_comment_notification skips an author who is no longer active" do
    comment = create_comment(@alice_member, @answer, content: "Great point")
    @bob_member.update!(activated_at: nil)
    assert_no_emails { CommentMailer.new_comment_notification(comment).deliver_now }
  end

  test "new_comment_notification skips a paused club" do
    comment = create_comment(@alice_member, @answer, content: "Great point")
    @club.update!(active: false)
    assert_no_emails { CommentMailer.new_comment_notification(comment).deliver_now }
  end

  test "new_comment_notification carries an unsubscribe link for the answer author" do
    comment = create_comment(@alice_member, @answer, content: "Great point")
    message = deliver(CommentMailer.new_comment_notification(comment))
    assert_unsubscribe_link message, @bob_member
  end

  test "new_comment_notification is skipped for your own answer" do
    comment = create_comment(@bob_member, @answer)
    assert_no_difference "ActionMailer::Base.deliveries.size" do
      CommentMailer.new_comment_notification(comment).deliver_now
    end
  end
end
