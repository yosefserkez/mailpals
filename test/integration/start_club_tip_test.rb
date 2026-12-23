require "test_helper"

# Home's "Got another group?" tip, and the new club form it opens.
class StartClubTipTest < ActionDispatch::IntegrationTest
  setup do
    @club = create_club(owner: users(:alice), title: "Book Club", delivery_frequency: 28, delivery_day: 5)
    @member = add_member(@club, users(:bob))
    sign_in_as users(:bob)
  end

  test "shows after three issues, once, and copies the club's schedule" do
    write_in(2)
    get clubs_path
    assert_select "[data-tip=start_club]", count: 0

    write_in(1)
    get clubs_path
    assert_select "[data-tip=start_club] a[href=?]", new_club_path(like: @club.id)

    get new_club_path(like: @club.id)
    assert_select "select[name=?] option[selected][value=?]", "club[delivery_frequency]", "28"
    assert_select "select[name=?] option[selected][value=?]", "club[delivery_day]", "5"

    post tip_dismissal_path("start_club")
    get clubs_path
    assert_select "[data-tip=start_club]", count: 0
  end

  test "not for someone who runs a club already" do
    write_in(3)
    create_club(owner: users(:bob), title: "Bob's own")
    get clubs_path
    assert_select "[data-tip=start_club]", count: 0
  end

  test "another club's settings stay private" do
    other = create_club(title: "Not yours", delivery_frequency: 365)
    get new_club_path(like: other.id)
    assert_select "option[selected][value=?]", "365", count: 0
  end

  private

  def write_in(count)
    count.times do
      issue = @club.generate_issue(Time.current, 1.week.from_now)
      create_answer(@member, question_for(issue))
    end
  end
end
