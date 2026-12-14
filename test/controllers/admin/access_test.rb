require "test_helper"

class Admin::AccessTest < ActionDispatch::IntegrationTest
  admin_emails "admin@example.com"

  test "signed-out visitor is sent to sign in" do
    get admin_root_path
    assert_redirected_to sign_in_path
  end

  test "signed-in non-admin is sent to root" do
    sign_in_as create_user
    get admin_root_path
    assert_redirected_to root_path
  end

  test "listed but unconfirmed user gets the confirmation page" do
    sign_in_as create_user(email: "admin@example.com")
    get admin_root_path
    assert_redirected_to admin_confirmation_path
    follow_redirect!
    assert_response :success
    assert_select "h2", /Confirm your email/
  end

  test "confirmed admin sees the overview" do
    sign_in_as create_admin
    AnalyticsEvent.record("push_reminder_opened", user: users(:bob))
    get admin_root_path
    assert_response :success
    assert_select "h2", "Answering"
    assert_select "tr", text: /Reminder tapped\s*1/
    assert_select "h2", "Email"
    get admin_root_path(window: 90)
    assert_response :success
  end

  test "token verification confirms the email and unlocks admin" do
    user = create_user(email: "admin@example.com")
    get identity_email_verification_path(sid: user.generate_token_for(:email_verification))
    assert user.reload.email_confirmed_at.present?
    assert user.admin?
  end

  test "jobs dashboard is gated by the same check" do
    # Literal paths: after a request into the engine, route helpers carry its mount prefix.
    get "/jobs"
    assert_redirected_to "/sign_in"

    sign_in_as create_user
    get "/jobs"
    assert_redirected_to "/"
  end

  test "listed unconfirmed user on jobs reaches the confirmation page" do
    sign_in_as create_user(email: "admin@example.com")
    get "/jobs"
    assert_redirected_to "/admin/confirmation"
  end

  test "old GET impersonation route is gone" do
    assert_raises(ActionController::RoutingError) do
      Rails.application.routes.recognize_path("/impersonate/1", method: :get)
    end
  end

  test "system page renders for admins, with the mail providers" do
    MailProviders::Spent.mark("resend", 2.hours.from_now)
    Rails.cache.increment(MailProviders::Monitor.counter_key("resend", :quota), 1)
    SentEmail.create!(mailer: "UserMailer", to: "a@example.com", provider: "mailjet")

    sign_in_as create_admin
    get admin_system_path
    assert_response :success
    assert_select "h2", "Mail providers today (UTC)"
    assert_select "td", text: /Quota spent until/
  end

  test "the errors page is for admins only" do
    # Literal paths: after a request into the engine, route helpers carry its prefix.
    get "/admin/errors"
    assert_redirected_to "http://www.example.com/sign_in"

    sign_in_as create_user
    get "/admin/errors"
    assert_redirected_to "http://www.example.com/"
  end

  test "an admin sees reported errors" do
    Rails.error.report(RuntimeError.new("Something broke"), handled: true)

    sign_in_as create_admin
    get "/admin/errors"
    assert_response :success
    assert_match "Something broke", response.body
  end
end
