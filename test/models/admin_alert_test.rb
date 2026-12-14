require "test_helper"

class AdminAlertTest < ActiveSupport::TestCase
  admin_emails "admin@example.com"

  setup { @admin = create_user(email: "admin@example.com") }

  test "emails the admins and pushes to their devices, once per key in the window" do
    subscribe_device(@admin)

    with_web_push do
      assert_enqueued_jobs 1, only: PushDeliveryJob do
        assert_enqueued_emails 1 do
          assert AdminAlert.notify("test", subject: "Mailjet is down", body: "No connection")
        end
      end

      assert_no_enqueued_jobs only: [ PushDeliveryJob, MailDeliveryJob ] do
        assert_not AdminAlert.notify("test", subject: "Mailjet is down", body: "No connection")
      end
    end
  end

  test "a new window sends again" do
    AdminAlert.notify("test", subject: "Down", body: "x", throttle: 1.hour)

    travel 61.minutes do
      assert_enqueued_emails(1) { AdminAlert.notify("test", subject: "Down", body: "x", throttle: 1.hour) }
    end
  end

  test "the alert email names the problem and links to the page" do
    mail = AdminMailer.alert(subject: "No mail provider will send", body: "Every provider refused.", url: "https://mailpals.net/admin/system")

    assert_equal [ "admin@example.com" ], mail.to
    assert_equal "[Mailpals] No mail provider will send", mail.subject
    assert_match "Every provider refused.", mail.body.encoded
    assert_match "/admin/system", mail.body.encoded
  end
end
