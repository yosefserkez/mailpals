require "test_helper"

class AccountPagesTest < ActionDispatch::IntegrationTest
  setup do
    @alice = users(:alice)
    sign_in_as @alice
  end

  test "password edit page" do
    get edit_password_path
    assert_response :success
    assert_select "h1", "Change your password"
    assert_select "input[name=password_challenge]"
  end

  test "password update with correct challenge" do
    patch password_path, params: { password_challenge: "password123", password: "newpass123", password_confirmation: "newpass123" }
    assert_redirected_to clubs_path
    assert @alice.reload.authenticate("newpass123")
  end

  test "password update with wrong challenge" do
    patch password_path, params: { password_challenge: "wrong", password: "newpass123", password_confirmation: "newpass123" }
    assert_response :unprocessable_entity
  end

  test "identity email edit page" do
    get edit_identity_email_path
    assert_response :success
    assert_select "h1", "Change your email"
    assert_select "form[action=?]", identity_email_path
  end

  test "identity email update enqueues verification" do
    assert_enqueued_emails 1 do
      patch identity_email_path, params: { email: "alice2@example.com", password_challenge: "password123" }
    end
    assert_redirected_to root_path
    assert_equal "alice2@example.com", @alice.reload.email
    assert_not @alice.verified?
  end

  test "resend email verification" do
    assert_enqueued_emails 1 do
      post identity_email_verification_path
    end
    assert_redirected_to root_path
  end

  test "authentication events page" do
    get authentications_events_path
    assert_response :success
    assert_select "h1", "Activity Log"
    assert_select "#sessions p", /signed_in/
  end

  test "updates index" do
    get updates_path
    assert_response :success
    assert_select "h1", "MailPals Updates"
    assert_select "a[href=?] h2", update_path("2024_03_15_exciting_updates"), "Exciting Updates"
  end

  test "updates show renders markdown" do
    get update_path("2024_03_15_exciting_updates")
    assert_response :success
    assert_select ".prose h1", /Exciting Updates/
  end
end
