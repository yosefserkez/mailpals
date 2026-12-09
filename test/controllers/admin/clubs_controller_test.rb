require "test_helper"

class Admin::ClubsControllerTest < ActionDispatch::IntegrationTest
  admin_emails "admin@example.com"

  setup do
    @admin = create_admin
    @club = create_club(title: "Book Club")
  end

  test "lists clubs and searches by title" do
    create_club(title: "Chess Club")
    sign_in_as @admin

    get admin_clubs_path(q: "book")
    assert_response :success
    assert_select "td a", text: "Book Club"
    assert_select "td a", text: "Chess Club", count: 0
  end

  test "filters paused clubs" do
    paused = create_club(title: "Sleepy Club")
    paused.update!(active: false)
    sign_in_as @admin

    get admin_clubs_path(status: "paused")
    assert_response :success
    assert_select "td a", text: "Sleepy Club"
    assert_select "td a", text: "Book Club", count: 0
  end

  test "shows a club with members and issues" do
    sign_in_as @admin

    get admin_club_path(@club)
    assert_response :success
    assert_select "h1", text: "Book Club"
    assert_select "td", text: @club.owner.display_name
    assert_select "td a", text: @club.issues.first.title
  end

  test "pausing a club removes unsent issues and writes an audit row" do
    sign_in_as @admin

    assert_difference -> { AdminAction.where(action: "club.update").count }, 1 do
      patch admin_club_path(@club), params: { club: { active: "0" } }
    end
    assert_redirected_to admin_club_path(@club)
    assert_not @club.reload.active
    assert_empty @club.issues.unsent
  end

  test "an admin pause is recorded as an admin suspension" do
    sign_in_as @admin
    patch admin_club_path(@club), params: { club: { active: "0" } }
    assert_equal "admin", @club.reload.pause_reason
  end

  test "an admin save of an auto-paused club turns it into a suspension that members cannot undo" do
    member = add_member(@club)
    @club.pause_for_inactivity!
    token = member.reload.generate_token_for(:club_wake)
    sign_in_as @admin

    travel 1.second
    patch admin_club_path(@club), params: { club: { active: "0" } }
    assert_equal "admin", @club.reload.pause_reason

    post club_wakeup_path(token: token)
    assert_response :unprocessable_entity
    assert @club.reload.inactive?
  end

  test "the club list shows why each paused club is paused" do
    sleepy = create_club(title: "Sleepy Club")
    sleepy.pause_for_inactivity!
    sign_in_as @admin

    get admin_clubs_path(status: "paused")
    assert_select "td", text: /\APaused \(inactivity\)/
  end

  test "filters clubs that are winding down" do
    quiet = create_club(title: "Quiet Club")
    quiet.update_columns(empty_issue_count: 2, first_empty_issue_at: 1.week.ago)
    napping = create_club(title: "Napping Club")
    napping.update_columns(active: false, paused_reason: "inactivity", empty_issue_count: 3)
    sign_in_as @admin

    get admin_clubs_path(status: "winding_down")
    assert_response :success
    assert_select "td a", text: "Quiet Club"
    assert_select "td a", text: "Napping Club", count: 0
    assert_select "td a", text: "Book Club", count: 0
  end

  test "filters paused clubs by reason" do
    owner = create_club(title: "Owner Club")
    owner.update!(active: false)
    legacy = create_club(title: "Legacy Club")
    legacy.update_columns(active: false, paused_reason: nil)
    admin = create_club(title: "Admin Club")
    admin.active = false
    admin.suspend_by_admin
    admin.save!
    napping = create_club(title: "Napping Club")
    napping.pause_for_inactivity!
    sign_in_as @admin

    get admin_clubs_path(status: "paused_owner")
    assert_select "td a", text: "Owner Club"
    assert_select "td a", text: "Legacy Club"
    assert_select "td a", text: "Admin Club", count: 0
    assert_select "td a", text: "Napping Club", count: 0
    assert_select "td a", text: "Book Club", count: 0

    get admin_clubs_path(status: "paused_admin")
    assert_select "td a", text: "Admin Club"
    assert_select "td a", text: "Owner Club", count: 0
    assert_select "td a", text: "Napping Club", count: 0

    get admin_clubs_path(status: "paused_inactivity")
    assert_select "td a", text: "Napping Club"
    assert_select "td a", text: "Admin Club", count: 0
    assert_select "td a", text: "Legacy Club", count: 0
  end

  test "an unknown status shows all clubs" do
    paused = create_club(title: "Sleepy Club")
    paused.update!(active: false)
    sign_in_as @admin

    get admin_clubs_path(status: "bogus")
    assert_response :success
    assert_select "td a", text: "Sleepy Club"
    assert_select "td a", text: "Book Club"
  end

  test "the club list shows the countdown and the pause date" do
    @club.update_columns(empty_issue_count: 2, first_empty_issue_at: 1.week.ago)
    sleepy = create_club(title: "Sleepy Club")
    travel_to Time.zone.local(2026, 11, 2, 12) do
      sleepy.pause_for_inactivity!
    end
    sign_in_as @admin

    get admin_clubs_path
    assert_select "th", text: "Empty issues"
    assert_select "tr:has(a:contains('Book Club')) td", text: "Winding down (2 empty)"
    assert_select "tr:has(a:contains('Book Club')) td", text: "2"
    assert_select "tr:has(a:contains('Sleepy Club')) td", text: "Paused (inactivity) since 2026-11-02"
    assert_select "tr:has(a:contains('Sleepy Club')) td", text: "—"
  end

  test "the club page shows the countdown when winding down" do
    @club.update_columns(empty_issue_count: 2, first_empty_issue_at: Time.zone.local(2026, 11, 20, 12))
    sign_in_as @admin

    get admin_club_path(@club)
    assert_select "dt", text: "Empty issues"
    assert_select "dd", text: "2"
    assert_select "dt", text: "First empty issue"
    assert_select "dd", text: "2026-11-20"
  end

  test "the club page shows why and when a club paused" do
    travel_to Time.zone.local(2026, 11, 2, 12) do
      @club.pause_for_inactivity!
    end
    sign_in_as @admin

    get admin_club_path(@club)
    assert_select "dt", text: "Pause reason"
    assert_select "dd", text: "inactivity"
    assert_select "dt", text: "Paused at"
    assert_select "dd", text: "2026-11-02 12:00"
    assert_select "dt", text: "Empty issues", count: 0
  end

  test "deleting a club whose members have answers succeeds and writes an audit row" do
    member = add_member(@club)
    question = @club.issues.first.issue_questions.first
    Answer.create!(member: member, issue_question: question, content: "Hello")
    sign_in_as @admin

    assert_difference -> { AdminAction.where(action: "club.delete").count }, 1 do
      delete admin_club_path(@club)
    end
    assert_redirected_to admin_clubs_path
    assert_not Club.exists?(@club.id)
    assert_equal 0, Answer.where(member_id: member.id).count
  end

  test "non-admin cannot manage clubs" do
    sign_in_as create_user

    get admin_clubs_path
    assert_redirected_to root_path
  end
end
