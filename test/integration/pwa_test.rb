require "test_helper"

class PwaTest < ActionDispatch::IntegrationTest
  test "manifest describes an installable app" do
    get "/manifest.json"
    assert_response :success
    manifest = JSON.parse(response.body)

    assert_equal "standalone", manifest["display"]
    assert_equal "/clubs?source=app", manifest["start_url"]
    assert(manifest["icons"].any? { |icon| icon["purpose"] == "maskable" })
    manifest["icons"].each do |icon|
      assert File.exist?(Rails.public_path.join(icon["src"].delete_prefix("/"))), icon["src"]
    end
  end

  test "service worker handles push and the offline page" do
    get "/service-worker.js"
    assert_response :success
    assert_match 'addEventListener("push"', response.body
    assert_match "/offline.html", response.body
    assert File.exist?(Rails.public_path.join("offline.html"))
  end

  test "manifest opens links in the app and takes shared photos" do
    get "/manifest.json"
    manifest = JSON.parse(response.body)
    assert_equal "preferred", manifest["handle_links"]
    assert_equal "/", manifest["scope"]
    assert_equal "/share", manifest.dig("share_target", "action")
    assert_equal "images[]", manifest.dig("share_target", "params", "files", 0, "name")
  end

  test "email links are https on mailpals.net, so phones open them in the app" do
    production = File.read(Rails.root.join("config/environments/production.rb"))
    assert_match(/default_url_options = \{ host: "mailpals\.net", protocol: "https" \}/, production)
  end

  test "pages cross-fade and the answer form keeps a draft per member and issue" do
    club = create_club(owner: users(:alice))
    issue = current_issue_for(club)
    sign_in_as users(:alice)
    get club_issue_new_reply_path(club, issue)
    assert_select "meta[name='view-transition'][content='same-origin']"
    assert_select "form[data-controller='answer-draft'][data-answer-draft-key-value=?]",
                  "mailpals:answer-draft:#{users(:alice).id}:#{issue.id}"
    assert_select "#answer-draft-notice[hidden]"
  end
end
