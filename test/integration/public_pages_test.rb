require "test_helper"

class PublicPagesTest < ActionDispatch::IntegrationTest
  test "landing page renders for a visitor" do
    get root_path
    assert_response :success
    assert_select "h1", "A letter your people write together."
    assert_select "a[href=?]", sign_up_path, text: "Start a club", count: 2
    assert_select "a[href=?]", sign_in_path, text: "Sign in"
    assert_select "link[rel=stylesheet][href*=tailwind]"
    assert_select "meta[name=description]"
    assert_select "meta[property='og:title']"
  end

  test "every page has a description and a link preview, so a shared invite link looks real" do
    get sign_in_path
    assert_select "meta[name=description][content*=?]", "newsletter"
    assert_select "meta[property='og:title']", count: 1
    get root_path
    assert_select "meta[property='og:title']", count: 1
    assert_select "meta[name=description]", count: 1
  end

  test "landing page shows a sample issue and a question without JavaScript" do
    get root_path
    assert_select "figure[aria-label*='sample issue']", text: /The Sunday Table/
    assert_select "[data-shuffle-target=item]", text: /strongly believed as a kid/
    assert_select "button[data-shuffle-target=button][hidden]"
  end

  test "landing page offers the app and says how to add it" do
    get root_path
    assert_select "h2", "On your home screen, too"
    assert_select "[data-controller=install-banner][hidden] button", "Add to home screen"
    assert_select "a[href='#add-to-home-screen']", "How to add it"
    assert_select "footer#add-to-home-screen" do
      assert_select "img[alt=MailPals]"
      assert_select "dt", "iPhone and iPad"
      assert_select "dt", "Android"
    end
  end

  test "landing page sends a signed-in member to their clubs" do
    sign_in_as users(:alice)
    get root_path
    assert_response :success
    assert_select "a[href=?]", clubs_path, text: "Go to your clubs", count: 2
    assert_select "a[href=?]", sign_up_path, count: 0
  end

  test "no page or AI summary calls MailPals open source or links to its code" do
    [ root_path, guides_path, *Guide.all.map { |guide| guide_path(guide) } ].each do |path|
      get path
      assert_response :success
      assert_no_match(/open.source|github\.com|MIT license/i, response.body, path)
    end
    assert_no_match(/open.source|github\.com|MIT/, Rails.root.join("public/llms.txt").read)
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
    get "/clubs"
    assert_response :moved_permanently
    assert_equal "https://mailpals.net/clubs", response.location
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
