require "test_helper"

class PushNotificationTest < ActiveSupport::TestCase
  setup do
    @club = create_club(owner: users(:alice), title: "Book Club")
    @alice = @club.membership(users(:alice))
    @bob = add_member(@club, users(:bob))
    @issue = current_issue_for(@club)
  end

  test "an answer reminder is a declarative push that opens the answer form" do
    payload = PushNotification.answer_reminder(@bob, @issue).payload
    notification = payload[:notification]
    reply_url = "http://example.com/clubs/#{@club.id}/issues/#{@issue.id}/reply?push=reminder"

    assert_equal 8030, payload[:web_push]
    assert_equal "✏️ Book Club", notification[:title]
    assert_match "#{@issue.title} goes out in", notification[:body]
    assert_equal reply_url, notification[:navigate]
    assert_equal [ { action: "answer", title: "Answer now", navigate: reply_url } ], notification[:actions]
  end

  test "a comment nudge names the commenter and links to the comment" do
    answer = create_answer(@bob, question_for(@issue))
    comment = create_comment(@alice, answer, content: "Love this")
    notification = PushNotification.new_comment(comment)

    assert_equal users(:bob), notification.user
    assert_match "commented on your answer: Love this", notification.payload.dig(:notification, :body)
    assert_match "#comment_#{comment.id}", notification.payload.dig(:notification, :navigate)
    assert_equal "Reply", notification.payload.dig(:notification, :actions, 0, :title)
  end

  test "queues nothing when push is off or the user has no device" do
    subscribe_device(users(:bob))
    assert_no_enqueued_jobs(only: PushDeliveryJob) do
      PushNotification.issue_delivered(@bob, @issue).deliver_later
    end

    with_web_push do
      assert_no_enqueued_jobs(only: PushDeliveryJob) do
        PushNotification.issue_delivered(@alice, @issue).deliver_later
      end
      assert_enqueued_jobs 1, only: PushDeliveryJob do
        PushNotification.issue_delivered(@bob, @issue).deliver_later
      end
    end
  end
end
