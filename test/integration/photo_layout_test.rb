require "test_helper"

# Row or Stack for an issue page's photos, saved on the member (User#photo_layout).
class PhotoLayoutTest < ActionDispatch::IntegrationTest
  PNG_BYTES = "\x89PNG\r\n\x1A\n".b + ("\0" * 32)

  setup do
    @user = users(:bob)
    sign_in_as @user
  end

  # A club issue where Bob's photo answer has two photos, so it shows as a row.
  def issue_with_photo_row
    club = create_club(owner: users(:alice))
    add_member(club, @user)
    issue = current_issue_for(club)
    question = issue.issue_questions.find_by!(section: "photo_wall")
    2.times do
      post club_issue_reply_photos_path(club, issue), params: { question_id: question.id,
        photo: Rack::Test::UploadedFile.new(StringIO.new(PNG_BYTES), "image/png", original_filename: "p.png") }
    end
    post club_issue_reply_path(club, issue), params: { answers: { question.id => { content: "" } } }
    [ club, issue ]
  end

  test "the issue page shows the toggle by the photos and the member's layout" do
    club, issue = issue_with_photo_row
    get club_issue_path(club, issue)
    assert_select "[data-photo-layout=row][data-controller~=photo-layout]"
    assert_select "button[name=photo_layout][value=row][aria-pressed=true]", text: "Row"
    assert_select "button[name=photo_layout][value=stacked][aria-pressed=false]", text: "Stack"
    assert_select "button[name=photo_layout]", count: 2

    @user.choose_photo_layout!("stacked")
    get club_issue_path(club, issue)
    assert_select "[data-photo-layout=stacked]"
    assert_select "button[value=stacked][aria-pressed=true]"
  end

  test "no toggle when no answer has more than one photo" do
    club = create_club(owner: users(:alice))
    add_member(club, @user)
    issue = current_issue_for(club)
    get club_issue_path(club, issue)
    assert_select "button[name=photo_layout]", count: 0
  end

  test "the default is the row" do
    assert_equal "row", User.new.photo_layout
  end

  test "choosing a layout saves it and counts the switch" do
    patch preferences_path, params: { photo_layout: "stacked" }, as: :json
    assert_response :no_content
    @user.reload
    assert_equal "stacked", @user.photo_layout
    assert_equal 1, @user.preferences["photo_layout_switches"]
    assert @user.preferences["photo_layout_set_at"].present?

    patch preferences_path, params: { photo_layout: "stacked" }, as: :json
    assert_equal 1, @user.reload.preferences["photo_layout_switches"]

    patch preferences_path, params: { photo_layout: "row" }, as: :json
    assert_equal [ "row", 2 ], @user.reload.preferences.values_at("photo_layout", "photo_layout_switches")
  end

  test "other preferences are kept" do
    @user.update!(preferences: { "something" => "else" })
    patch preferences_path, params: { photo_layout: "stacked" }, as: :json
    assert_equal "else", @user.reload.preferences["something"]
  end

  test "an unknown layout is refused" do
    patch preferences_path, params: { photo_layout: "grid" }, as: :json
    assert_response :bad_request
    assert_equal({}, @user.reload.preferences)
  end

  test "without JavaScript the form comes back to the page" do
    patch preferences_path, params: { photo_layout: "stacked" }, headers: { "HTTP_REFERER" => "http://www.example.com/clubs" }
    assert_redirected_to "http://www.example.com/clubs"
  end

  test "signed out, nothing saves" do
    reset!
    patch preferences_path, params: { photo_layout: "stacked" }, as: :json
    assert_not_equal 204, response.status
    assert_equal({}, @user.reload.preferences)
  end
end
