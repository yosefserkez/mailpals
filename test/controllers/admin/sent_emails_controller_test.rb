require "test_helper"
require "minitest/mock"

class Admin::SentEmailsControllerTest < ActionDispatch::IntegrationTest
  admin_emails "admin@example.com"

  setup do
    @admin = create_admin
    sign_in_as @admin
  end

  def log_email(mailer:, to:, created_at: Time.current, action: "x", message_id: "re_123")
    SentEmail.create!(mailer: mailer, action: action, to: to, subject: "Hello", message_id: message_id, created_at: created_at)
  end

  test "index filters by mailer and date range and shows counts per mailer" do
    log_email(mailer: "UserMailer", to: "recent@example.com", created_at: 2.days.ago)
    log_email(mailer: "UserMailer", to: "old@example.com", created_at: 20.days.ago)
    log_email(mailer: "IssueMailer", to: "issue@example.com", created_at: 2.days.ago)

    get admin_sent_emails_path(mailer: "UserMailer", from: 5.days.ago.to_date.iso8601, to: Date.current.iso8601)
    assert_response :success
    assert_select "td", text: "recent@example.com"
    assert_select "td", text: "old@example.com", count: 0
    assert_select "td", text: "issue@example.com", count: 0

    get admin_sent_emails_path
    assert_select "[data-mailer-count='UserMailer']", text: /2/
    assert_select "[data-mailer-count='IssueMailer']", text: /1/
  end

  test "index filters by recipient" do
    log_email(mailer: "UserMailer", to: "alice@example.com")
    log_email(mailer: "UserMailer", to: "bob@example.com")

    get admin_sent_emails_path(recipient: "alice")
    assert_select "td", text: "alice@example.com"
    assert_select "td", text: "bob@example.com", count: 0
  end

  test "refresh_status shows the Resend status" do
    email = log_email(mailer: "UserMailer", to: "a@example.com")

    Resend::Emails.stub(:get, ->(id) { { id: id, last_event: "delivered" } }) do
      post refresh_status_admin_sent_email_path(email)
    end
    assert_redirected_to admin_sent_email_path(email)
    follow_redirect!
    assert_match "delivered", response.body
  end

  test "refresh_status shows an alert when Resend fails" do
    email = log_email(mailer: "UserMailer", to: "a@example.com")

    Resend::Emails.stub(:get, ->(_id) { raise Resend::Error::InvalidRequestError.new("Email not found", 404) }) do
      post refresh_status_admin_sent_email_path(email)
    end
    assert_redirected_to admin_sent_email_path(email)
    assert_match "Email not found", flash[:alert]
  end

  test "non-admin cannot view the log" do
    reset!
    sign_in_as create_user
    get admin_sent_emails_path
    assert_redirected_to root_path
  end
end
