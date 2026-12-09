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
