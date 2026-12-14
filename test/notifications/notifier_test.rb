require "test_helper"

class NotifierTest < ActiveSupport::TestCase
  setup do
    @club = create_club(owner: users(:alice), title: "Book Club")
    @bob = add_member(@club, users(:bob))
    @issue = current_issue_for(@club)
    answer = create_answer(@bob, question_for(@issue))
    @comment = create_comment(@club.membership(users(:alice)), answer)
    @pushes = []
  end

  def reachable!(user = users(:bob))
    subscribe_device(user)
    user.update!(app_last_opened_at: 1.day.ago)
  end

  # Runs the block with push on and every push accepted (or refused with error).
  def with_push(error: nil)
    with_web_push do
      stub_method(WebPush, :payload_send, ->(**args) {
        raise error if error

        @pushes << JSON.parse(args[:message])
      }) { yield }
    end
  end

  test "push or email: a member we can't reach by push gets the email" do
    with_push do
      assert_enqueued_email_with CommentMailer, :new_comment_notification, args: [ @comment ] do
        assert_equal [ "email" ], Notifier.deliver(CommentNotification.new(@comment))
      end
    end
    assert_empty @pushes
  end

  test "push or email: a member we can reach gets the push and no email" do
    reachable!
    with_push do
      assert_no_enqueued_emails do
        assert_equal [ "push" ], Notifier.deliver(CommentNotification.new(@comment))
      end
    end
    assert_equal 1, @pushes.size
    assert_match "commented on your answer", @pushes.first.dig("notification", "body")
  end

  test "push or email: the email goes when no device takes the push" do
    reachable!
    with_push(error: Net::OpenTimeout.new) do
      assert_enqueued_emails(1) { assert_equal [ "email" ], Notifier.deliver(CommentNotification.new(@comment)) }
    end
  end

  test "push or email: no push means the nudges cover it, so nothing goes" do
    reachable!
    with_push do
      assert_no_enqueued_emails do
        assert_empty Notifier.deliver(ReminderNotification.new(@bob, @issue))
      end
    end
    assert_empty @pushes
  end

  test "both: the newsletter goes by email, with a push to any device" do
    subscribe_device(users(:bob))
    with_push do
      assert_enqueued_email_with IssueMailer, :deliver_issue, args: [ @bob, @issue ] do
        assert_equal %w[push email], Notifier.deliver(IssueDeliveredNotification.new(@bob, @issue))
      end
    end
    assert_equal 1, @pushes.size
  end

  test "nothing goes when the notification no longer applies" do
    @bob.update!(activated_at: nil)
    assert_no_enqueued_emails { assert_empty Notifier.deliver(CommentNotification.new(@comment)) }
  end

  test "deliver_later decides when the job runs, after any wait" do
    queue_notifications
    assert_enqueued_with(job: NotificationJob, args: [ "ReminderNotification", @bob, @issue, { final: true } ], at: 2.hours.from_now) do
      Notifier.deliver_later(ReminderNotification, @bob, @issue, final: true, wait: 2.hours)
    end

    reachable!
    with_push do
      assert_no_enqueued_emails { perform_enqueued_jobs(only: NotificationJob) }
    end
  end

  test "the job takes only notification classes" do
    assert_raises(ArgumentError) { NotificationJob.perform_now("User", @bob) }
  end

  test "reachable by push: push on, a device, and the app opened in the last 30 days" do
    user = users(:bob)
    with_web_push do
      assert_not user.reachable_by_push?, "no device"
      subscribe_device(user)
      assert_not user.reachable_by_push?, "never opened the app"
      user.update!(app_last_opened_at: 31.days.ago)
      assert_not user.reachable_by_push?, "not opened lately"
      user.update!(app_last_opened_at: 2.days.ago)
      assert user.reachable_by_push?
    end
    assert_not user.reachable_by_push?, "push is off"
  end

  test "club pushes link where the email does" do
    member = @bob
    last_call = PushNotification.quiet_issue(member, @issue, 1).payload[:notification]
    assert_match "Last call", last_call[:body]
    assert_equal "http://example.com/clubs", last_call[:navigate]

    napping = PushNotification.napping(member).payload[:notification]
    assert_match %r{/wake/}, napping[:navigate]
    assert_equal "Wake it up", napping[:actions].first[:title]

    woken = PushNotification.woken(@club.membership(users(:alice)), member).payload[:notification]
    assert_match "woke the club up", woken[:body]
    assert_match %r{/clubs/#{@club.id}\z}, woken[:navigate]
  end
end
