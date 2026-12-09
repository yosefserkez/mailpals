require "test_helper"

class MarketingUnsubscribesControllerTest < ActionDispatch::IntegrationTest
  setup do
    @user = create_user
    @token = @user.generate_token_for(:marketing_unsubscribe)
  end

  test "confirm page renders without sign-in" do
    get marketing_unsubscribe_path(@token)
    assert_response :success
    assert_select "button", "Unsubscribe"
  end

  test "one-click POST opts the user out and removes them from marketable users" do
    post marketing_unsubscribe_path(@token)
    assert_response :success
    assert @user.reload.marketing_opted_out?
    assert_not_includes User.marketable, @user
  end

  test "POST without an authenticity token still works" do
    ActionController::Base.allow_forgery_protection = true
    post marketing_unsubscribe_path(@token)
    assert @user.reload.marketing_opted_out?
  ensure
    ActionController::Base.allow_forgery_protection = false
  end

  test "invalid token returns 404" do
    get marketing_unsubscribe_path("nope")
    assert_response :not_found
  end

  test "club unsubscribe route still goes to members" do
    assert_equal "members#unsubscribe", Rails.application.routes.recognize_path("/unsubscribe/abc").values_at(:controller, :action).join("#")
  end
end
