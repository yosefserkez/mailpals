require "test_helper"

class AuthenticationTest < ActionDispatch::IntegrationTest
  test "sign in page" do
    get sign_in_path
    assert_response :success
    assert_select "form[action=?]", sign_in_path do
      assert_select "input[name=email]"
      assert_select "input[name=password]"
    end
  end

  test "sign up page" do
    get sign_up_path
    assert_response :success
    assert_select "form[action=?]", sign_up_path do
      assert_select "input[name=name]"
      assert_select "select[name=timezone]"
    end
  end

  test "signed in user visiting sign in is sent to clubs" do
    sign_in_as users(:alice)
    get sign_in_path
    assert_redirected_to clubs_path
  end

  test "the dev-only masquerade route does not exist outside development" do
    post "/users/#{users(:alice).id}/masquerade"
    assert_response :not_found
    assert_nil cookies[:session_token].presence
  end

  test "sign up creates a user and session" do
    assert_difference [ "User.count", "Session.count" ], 1 do
      assert_enqueued_emails 1 do
        post sign_up_path, params: {
          name: "Dana New", email: "Dana@Example.com", password: "secret123",
          password_confirmation: "secret123", timezone: "UTC"
        }
      end
    end
    assert_redirected_to edit_identity_email_path
    user = User.find_by!(email: "dana@example.com")
    assert_not user.verified?
    assert_equal "dana", user.username

    follow_redirect!
    assert_response :success
    assert_select "h1", "Verify your email"
    assert_select "form[action=?]", identity_email_verification_path
  end

  test "sign up with mismatched password re-renders" do
    assert_no_difference "User.count" do
      post sign_up_path, params: {
        name: "Dana", email: "dana@example.com", password: "secret123", password_confirmation: "nope"
      }
    end
    assert_response :unprocessable_entity
    assert_select "form[action=?]", sign_up_path
  end

  test "sign in with valid credentials" do
    post sign_in_path, params: { email: "alice@example.com", password: "password123" }
    assert_redirected_to clubs_path
    assert_equal "signed_in", users(:alice).events.last.action
  end

  test "sign in with wrong password" do
    post sign_in_path, params: { email: "alice@example.com", password: "wrong" }
    assert_redirected_to sign_in_path(email_hint: "alice@example.com")
    assert_equal "That email or password is incorrect. Try again.", flash[:alert]
  end

  test "protected page redirects to sign in and back after sign in" do
    get edit_password_path
    assert_redirected_to sign_in_path
    post sign_in_path, params: { email: "alice@example.com", password: "password123" }
    assert_redirected_to edit_password_path
  end

  test "sign out destroys the session" do
    sign_in_as users(:alice)
    session_record = users(:alice).sessions.last
    delete session_path(session_record)
    assert_redirected_to root_path
    assert_not Session.exists?(session_record.id)
  end

  test "password reset request page" do
    get new_identity_password_reset_path
    assert_response :success
    assert_select "form[action=?]", identity_password_reset_path
  end

  test "password reset request enqueues an email" do
    assert_enqueued_emails 1 do
      post identity_password_reset_path, params: { email: "alice@example.com" }
    end
    assert_redirected_to sign_in_path
  end

  test "password reset request for unknown email looks the same as for a known one" do
    post identity_password_reset_path, params: { email: "alice@example.com" }
    known_notice = flash[:notice]

    assert_no_enqueued_emails do
      post identity_password_reset_path, params: { email: "nobody@example.com" }
    end
    assert_redirected_to sign_in_path
    assert_equal known_notice, flash[:notice]
    assert_nil flash[:alert]
  end

  test "password reset edit and update with a valid token" do
    user = users(:alice)
    sid = user.generate_token_for(:password_reset)

    get edit_identity_password_reset_path(sid: sid)
    assert_response :success
    assert_select "input[name=sid][value=?]", sid

    patch identity_password_reset_path, params: { sid: sid, password: "newpass123", password_confirmation: "newpass123" }
    assert_redirected_to sign_in_path
    assert user.reload.authenticate("newpass123")
  end

  test "password reset with an invalid token" do
    get edit_identity_password_reset_path(sid: "bogus")
    assert_redirected_to new_identity_password_reset_path
  end

  test "email verification link verifies the user" do
    user = users(:alice)
    create_club(owner: user)
    user.update_column(:verified, false)
    get identity_email_verification_path(sid: user.generate_token_for(:email_verification))
    assert_redirected_to clubs_path
    assert user.reload.verified?
  end

  test "a new person with no club lands on starting one once verified" do
    user = create_user(verified: false)
    get identity_email_verification_path(sid: user.generate_token_for(:email_verification))
    assert_redirected_to new_club_path
  end

  test "the verify link brings you back to the page that asked for it" do
    user = create_user(verified: false)
    sign_in_as user
    get new_club_path
    assert_redirected_to edit_identity_email_path
    get identity_email_verification_path(sid: user.generate_token_for(:email_verification))
    assert_redirected_to new_club_path
  end
end
