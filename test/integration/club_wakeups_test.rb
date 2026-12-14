require "test_helper"

class ClubWakeupsTest < ActionDispatch::IntegrationTest
  setup do
    @club = create_club(owner: users(:alice), title: "Book Club")
    @owner = @club.membership(users(:alice))
    @bob = add_member(@club, users(:bob))
  end

  test "the wake-up page shows a button and changes nothing" do
    @club.pause_for_inactivity!
    token = wake_token(@bob)

    get club_wakeup_path(token: token)

    assert_response :success
    assert_select "form[action=?][method=post]", club_wakeup_path(token: token)
    assert @club.reload.paused_for_inactivity?
  end

  test "a member wakes an inactivity-paused club without signing in" do
    @club.pause_for_inactivity!

    assert_enqueued_email_with ClubActivityMailer, :woken, args: [ @owner, @bob ] do
      post club_wakeup_path(token: wake_token(@bob))
    end

    assert_redirected_to root_path
    @club.reload
    assert @club.active?
    assert_nil @club.pause_reason
    assert_equal 2, @club.issues.unsent.count
  end

  test "a link from before a wake-and-repause cycle no longer works" do
    @club.pause_for_inactivity!
    old_token = wake_token(@bob)
    @club.update!(active: true)
    travel 1.second
    @club.pause_for_inactivity!

    post club_wakeup_path(token: old_token)

    assert_response :unprocessable_entity
    assert @club.reload.inactive?
  end

  test "an admin-suspended club stays paused" do
    @club.pause_for_inactivity!
    token = wake_token(@bob)
    @club.suspend_by_admin
    @club.save!

    post club_wakeup_path(token: token)

    assert_response :unprocessable_entity
    assert_equal "admin", @club.reload.pause_reason
    assert_select "h1", "This club can't be woken from here"
  end

  test "an owner-paused club stays paused" do
    @club.update!(active: false)
    post club_wakeup_path(token: wake_token(@bob))
    assert_response :unprocessable_entity
    assert_equal "owner", @club.reload.pause_reason
  end

  test "a member who left the club cannot wake it" do
    @club.pause_for_inactivity!
    token = wake_token(@bob)
    @bob.destroy
    post club_wakeup_path(token: token)
    assert_response :unprocessable_entity
    assert @club.reload.inactive?
  end

  test "a garbage token shows the friendly message" do
    get club_wakeup_path(token: "nope")
    assert_response :unprocessable_entity
    assert_select "h1", "This club can't be woken from here"
  end

  private

  def wake_token(member)
    member.reload.generate_token_for(:club_wake)
  end
end
