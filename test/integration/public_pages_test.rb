require "test_helper"

class PublicPagesTest < ActionDispatch::IntegrationTest
  test "landing page renders for a visitor" do
    get root_path
    assert_response :success
    assert_select "h1", "A group newsletter for the people you miss"
    assert_select "a[href=?]", sign_up_path, text: "Start your club"
    assert_select "a[href=?]", sign_in_path, text: "Sign in"
    assert_select "link[rel=stylesheet][href*=tailwind]"
  end

  test "landing page has a title, description and preview card" do
    get root_path
    assert_select "title", "MailPals: private group newsletters for friends and family"
    assert_select "meta[name=description][content*=?]", "one email with all the answers"
    assert_select "meta[property='og:title'][content]"
    assert_select "meta[property='og:description'][content]"
    assert_select "meta[property='og:image'][content^='http']"
    assert_select "meta[name='twitter:card'][content=summary]"
  end

  test "landing page shows My Clubs when signed in" do
    sign_in_as users(:alice)
    get root_path
    assert_response :success
    assert_select "a[href=?]", clubs_path, text: "My Clubs"
  end

  test "health check" do
    get rails_health_check_path
    assert_response :success
  end

  test "pwa manifest" do
    get "/manifest.json"
    assert_response :success
    assert_equal "MailPals", JSON.parse(response.body)["name"]
  end

  test "pwa service worker" do
    get "/service-worker.js"
    assert_response :success
  end

  test "www host redirects to the canonical domain" do
    host! "www.mailpals.net"
    get "/clubs?sort_by=title_asc"
    assert_response :moved_permanently
    assert_equal "https://mailpals.net/clubs?sort_by=title_asc", response.location
  end

  test "updates require sign in" do
    get updates_path
    assert_redirected_to sign_in_path
  end

  test "mission control jobs dashboard is admin only" do
    sign_in_as users(:alice)
    get "/jobs"
    assert_redirected_to "/"
  end

  test "omniauth failure redirects to sign in with a fixed message" do
    get "/auth/failure", params: { message: "Your account is locked. Call 555-123-4567" }
    assert_redirected_to sign_in_path
    assert_equal "Sign in with that provider failed. Try again, or sign in with your email and password.", flash[:alert]
  end

  test "random question json is public" do
    club = create_club(owner: users(:alice))
    get random_question_club_path(club)
    assert_response :success
    assert JSON.parse(response.body)["prompt"].present?
  end
end
