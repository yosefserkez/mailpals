require "test_helper"

class WeeklyNoteUnsubscribesControllerTest < ActionDispatch::IntegrationTest
  setup do
    @user = create_user
    @token = @user.generate_token_for(:weekly_note_unsubscribe)
  end

  test "the page asks first and changes nothing" do
    get weekly_note_unsubscribe_path(@token)
    assert_response :success
    assert_select "button", "Turn it off"
    assert_nil @user.reload.weekly_note_opted_out_at
  end

  test "POST turns it off, without sign-in or a CSRF token" do
    ActionController::Base.allow_forgery_protection = true
    post weekly_note_unsubscribe_path(@token)
    assert_redirected_to weekly_note_unsubscribe_path(@token)
    assert @user.reload.weekly_note_opted_out?
    follow_redirect!
    assert_select "button", "Turn it back on"
  ensure
    ActionController::Base.allow_forgery_protection = false
  end

  test "DELETE turns it back on" do
    @user.update!(weekly_note_opted_out_at: 1.day.ago)
    delete weekly_note_unsubscribe_path(@token)
    assert_redirected_to weekly_note_unsubscribe_path(@token)
    assert_not @user.reload.weekly_note_opted_out?
    follow_redirect!
    assert_select "button", "Turn it off"
  end

  test "a bad token is a 404" do
    get weekly_note_unsubscribe_path("nope")
    assert_response :not_found
    post weekly_note_unsubscribe_path("nope")
    assert_response :not_found
  end
end
