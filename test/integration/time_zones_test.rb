require "test_helper"

class TimeZonesTest < ActionDispatch::IntegrationTest
  test "needs a signed-in user" do
    patch time_zone_path, as: :json, params: { time_zone: "Asia/Tokyo" }
    assert_redirected_to sign_in_path
  end

  test "saves the browser's zone for a user who has none yet" do
    users(:bob).update!(timezone: "UTC")
    sign_in_as users(:bob)

    patch time_zone_path, as: :json, params: { time_zone: "Asia/Tokyo" }
    assert_response :no_content
    assert_equal "Tokyo", users(:bob).reload.timezone
  end

  test "keeps a zone the user already has" do
    sign_in_as users(:bob)

    patch time_zone_path, as: :json, params: { time_zone: "Asia/Tokyo" }
    assert_response :no_content
    assert_equal "Eastern Time (US & Canada)", users(:bob).reload.timezone
  end

  test "pages ask the browser for its zone only while the user has none" do
    users(:bob).update!(timezone: "UTC")
    sign_in_as users(:bob)
    get clubs_path
    assert_select "[data-controller='time-zone']"

    users(:bob).update!(timezone: "Tokyo")
    get clubs_path
    assert_select "[data-controller='time-zone']", count: 0
  end
end
