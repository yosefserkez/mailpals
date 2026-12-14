require "test_helper"

# The parts of every signed-in page and of home that aren't Up next or the clubs list:
# the account menu, the account page and the tips.
class HomeTest < ActionDispatch::IntegrationTest
  setup do
    @bob = users(:bob)
    @club = create_club(owner: users(:alice), title: "Book Club")
    add_member(@club, @bob)
  end

  test "every signed-in page has the account menu, and the footer keeps just the logo and the contact email" do
    sign_in_as @bob
    issue = current_issue_for(@club)
    [ clubs_path, club_issues_path(@club), club_issue_new_reply_path(@club, issue), edit_password_path, account_path ].each do |path|
      get path
      assert_response :success, path
      assert_select "details#account-menu", 1, path do
        assert_select "summary", text: "B"
        assert_select "*", text: @bob.email
        assert_select "a[href=?]", account_path, text: "Account settings"
        assert_select "a[href=?]", clubs_path, text: "Home"
        assert_select "a[href=?]", new_club_path, text: /Create a club/
        assert_select "a[href=?]", club_issues_path(@club), text: @club.title
        assert_select "form[action=?] button[data-turbo-confirm]", session_path(@bob.sessions.last), text: "Sign out"
        assert_select "button.danger", count: 0
      end
      # The logo goes home, not to the front page.
      assert_select "[data-site-header] a[href=?] img[alt=?]", clubs_path, "MailPals home"
      assert_select "footer", text: /Signed in as/, count: 0
      assert_select "footer button", count: 0
      assert_select "footer a[href=?]", "mailto:hi@mailpals.net", text: "hi@mailpals.net"
    end
  end

  test "signed-out pages have no account menu" do
    get sign_in_path
    assert_select "#account-menu", count: 0
  end

  test "pages without the footer logo still end with the contact email" do
    [ sign_in_path, sign_up_path, new_identity_password_reset_path ].each do |path|
      get path
      assert_select "footer a[href=?]", "mailto:hi@mailpals.net", { count: 1 }, path
    end
  end

  test "the account page links email, password and devices, and nothing else" do
    sign_in_as @bob
    get account_path
    assert_response :success
    assert_select "h1", "Account settings"
    assert_select "a[href=?]", edit_identity_email_path, text: "Change email"
    assert_select "a[href=?]", edit_password_path, text: "Change password"
    assert_select "a[href=?]", sessions_path, text: "Devices and sessions"
    assert_select "a[href=?]", clubs_path
    assert_select "form[action*=masquerade]", count: 0
  end

  test "devices and sessions lists this user's sessions, with a way back" do
    sign_in_as @bob
    get sessions_path
    assert_response :success
    assert_select "#sessions [id^=session_]", @bob.sessions.count
    assert_select "a[href=?]", account_path
  end

  test "the account pages lead back to the account page" do
    sign_in_as @bob
    get edit_password_path
    assert_select "a[href=?]", account_path
    get edit_identity_email_path
    assert_select "a[href=?]", account_path
  end

  test "a new member gets one tip card, hidden until the browser says it applies" do
    sign_in_as @bob
    with_web_push do
      get clubs_path
    end
    assert_select "#tip[hidden]", 1
    assert_select "#tip [data-tip=install] [data-controller=install-banner]"
    assert_select "#tip [data-tip=nudges] [data-controller=push][data-push-tip-value=true]"
    assert_select "#tip form[action=?][method=post]", tip_dismissal_path("install"), text: "Got it"
    assert_select "#tip form[action=?][method=post]", tip_dismissal_path("nudges"), text: "Got it"
  end

  test "an app user never gets the install tip" do
    @bob.update_column(:app_last_opened_at, Time.current)
    sign_in_as @bob
    get clubs_path
    assert_select "#tip [data-tip=install]", count: 0
  end

  test "the nudge tip needs push turned on" do
    sign_in_as @bob
    get clubs_path
    assert_select "#tip [data-tip=nudges]", count: 0
  end

  test "Got it hides the tip on every device, and Account settings keeps it" do
    sign_in_as @bob
    post tip_dismissal_path("install")
    assert_redirected_to clubs_path
    assert_equal [ "install" ], @bob.reload.dismissed_tips

    get clubs_path
    assert_select "#tip [data-tip=install]", count: 0
    get account_path
    assert_select "#app #install-banner"
  end

  test "Got it with Turbo takes the card away in place" do
    sign_in_as @bob
    post tip_dismissal_path("install"), as: :turbo_stream
    assert_response :success
    assert_select "turbo-stream[action=remove][target=tip]"
  end

  test "dismissing twice keeps one entry, and an unknown tip is refused" do
    sign_in_as @bob
    2.times { post tip_dismissal_path("install") }
    assert_equal [ "install" ], @bob.reload.dismissed_tips

    post tip_dismissal_path("bogus")
    assert_response :not_found
    assert_equal [ "install" ], @bob.reload.dismissed_tips
  end

  test "no tip card once every tip is dismissed" do
    @bob.update!(dismissed_tips: User::TIPS)
    sign_in_as @bob
    with_web_push { get clubs_path }
    assert_select "#tip", count: 0
  end

  test "a tip is dismissed only by a signed-in POST" do
    post tip_dismissal_path("install")
    assert_redirected_to sign_in_path
    assert_raises(ActionController::RoutingError, ActiveRecord::RecordNotFound) { Rails.application.routes.recognize_path(tip_dismissal_path("install"), method: :get) }
  end
end
