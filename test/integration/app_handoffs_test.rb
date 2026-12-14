require "test_helper"

class AppHandoffsTest < ActionDispatch::IntegrationTest
  setup do
    @bob = users(:bob)
    @club = create_club(owner: users(:alice), title: "Book Club")
    @member = add_member(@club, @bob)
    @issue = current_issue_for(@club)
    @token = @bob.generate_token_for(:app_handoff)
    @reply_path = "/clubs/#{@club.id}/issues/#{@issue.id}/reply"
  end

  test "an email link drops the token from the address bar and stores nothing on the server" do
    get "#{@reply_path}?h=#{@token}&answer=5"
    assert_redirected_to "#{@reply_path}?answer=5"
    assert_nil AppHandoff.claim(@bob), "GET must not change server state"
  end

  test "signed out in Safari, the sign-in page carries the handoff banner" do
    get "#{@reply_path}?h=#{@token}"
    follow_redirect!
    follow_redirect!
    assert_equal sign_in_path, path
    assert_select "#app-handoff-banner[hidden][data-app-handoff-path-value=?]", @reply_path
    assert_select "#app-handoff-banner[data-app-handoff-token-value=?]", @token

    get sign_in_path
    assert_select "#app-handoff-banner", count: 0, message: "the banner shows on one page only"
  end

  test "Safari records the page for the member's app" do
    post app_handoff_path, params: { token: @token, path: @reply_path }, as: :json
    assert_response :no_content
    assert_equal @reply_path, AppHandoff.claim(@bob)
  end

  test "a bad token or an off-site path records nothing" do
    post app_handoff_path, params: { token: "nope", path: @reply_path }, as: :json
    assert_response :unprocessable_entity
    post app_handoff_path, params: { token: @token, path: "//evil.com" }, as: :json
    assert_response :unprocessable_entity
    assert_nil AppHandoff.claim(@bob)
  end

  test "the app claims the page once and reports that the member uses it" do
    AppHandoff.record(@bob, @reply_path)
    sign_in_as @bob
    post claim_app_handoff_path, as: :json
    assert_equal({ "path" => @reply_path }, response.parsed_body)
    assert @bob.reload.uses_app?

    post claim_app_handoff_path, as: :json
    assert_equal({ "path" => nil }, response.parsed_body)
  end

  test "a signed-out claim gets 401, not a sign-in redirect" do
    post claim_app_handoff_path, as: :json
    assert_response :unauthorized
  end

  test "members who use the app don't see the install offer" do
    sign_in_as @bob
    get account_path
    assert_select "#install-banner"
    assert_select "#account-menu [data-app-offer]"

    @bob.opened_app!
    get account_path
    assert_select "#install-banner", count: 0
    assert_select "#account-menu [data-app-offer]", count: 0
  end
end
