require "test_helper"

# The limits in docs/plans/2026-12-15-0000-feat-spam-prevention-plan.md: a member cap per
# club, a club allowance that grows with a proven club, invitations held when they go
# unanswered, and the form guard on sign-up, new club and invite.
class SpamPreventionTest < ActionDispatch::IntegrationTest
  setup do
    @alice = users(:alice)
    @bob = users(:bob)
    @club = create_club(owner: @alice, title: "Alice's Club")
    add_member(@club, @bob)
  end

  def invite(club, email, **params)
    post club_members_path(club), params: { member: { display_name: email.split("@").first, user_email: email, role: "member" } }.merge(params)
  end

  def fill(club, upto)
    (upto - club.members.count).times { |i| add_member(club, create_user(name: "Pal #{i}"), active: i.even?) }
  end

  # A club people use: two members besides the owner, and an issue with two writers.
  def prove!(club)
    add_member(club, create_user(name: "Cleo")) if club.active_members.where.not(role: :owner).count < 2
    issue = current_issue_for(club)
    question = question_for(issue)
    club.active_members.first(2).each { |member| create_answer(member, question, content: "Hi from #{member.display_name}") }
    issue.update_column(:sent_at, Time.current)
  end

  # Member cap

  test "a club holds at most 25 people, pending invitations included" do
    fill(@club, InviteLimits::MAX_MEMBERS_PER_CLUB)
    sign_in_as @alice
    assert_no_difference "Member.count" do
      invite(@club, "one.more@example.com")
    end
    assert_match "the most a club can have", flash[:alert].to_s

    get club_members_path(@club, invite: 1)
    assert_select "[data-member-count]", "25 of 25 people"
    assert_select "#club-full"
    assert_select "#new-member-modal", count: 0
  end

  test "the invite link can't overfill a club" do
    fill(@club, InviteLimits::MAX_MEMBERS_PER_CLUB)
    carol = create_user(name: "Carol")
    sign_in_as carol
    assert_no_difference "Member.count" do
      post join_by_code_path(@club.invite_code)
    end
    assert_redirected_to clubs_url
    assert_match "is full", flash[:alert]
  end

  test "an admin can raise one club's member limit" do
    fill(@club, InviteLimits::MAX_MEMBERS_PER_CLUB)
    @club.update!(member_limit: 30)
    sign_in_as @alice
    assert_difference "Member.count", 1 do
      invite(@club, "one.more@example.com")
    end
  end

  test "a club already past the cap keeps everyone, and its invitees can still accept" do
    fill(@club, InviteLimits::MAX_MEMBERS_PER_CLUB)
    @club.update_column(:member_limit, 5) # as if the cap were lower than an older club
    pending = @club.members.pending.first
    sign_in_as pending.user
    post accept_invitation_path(@club)
    assert pending.reload.active?
    assert_equal 25, @club.members.count
  end

  test "the members page shows how many people are in the club" do
    sign_in_as @alice
    get club_members_path(@club, invite: 1)
    assert_select "[data-member-count]", "2 of 25 people"
  end

  # Club allowance

  test "a new person can start three clubs, then gets a note instead of the form" do
    carol = create_user(name: "Carol")
    sign_in_as carol
    3.times { |i| post clubs_path, params: { club: { title: "Club #{i}", timezone: "UTC" } } }
    assert_equal 3, carol.owned_clubs.count

    get new_club_path
    assert_select "[data-club-limit]", /once one of your clubs is up and running/
    assert_select "form[action=?]", clubs_path, count: 0

    assert_no_difference "Club.count" do
      post clubs_path, params: { club: { title: "Club 4", timezone: "UTC" } }
    end
    assert_response :unprocessable_entity
  end

  test "paused clubs count toward the allowance" do
    2.times { |i| create_club(owner: @alice, title: "More #{i}").update!(active: false, paused_reason: "owner") }
    sign_in_as @alice
    get new_club_path
    assert_select "[data-club-limit]"
  end

  test "a proven club lets its owner start up to ten" do
    2.times { |i| create_club(owner: @alice, title: "More #{i}") }
    assert_not @alice.can_create_club?
    prove!(@club)
    assert @club.reload.proven?
    assert @alice.reload.can_create_club?
    assert_equal ClubLimits::PROVEN, ClubLimits.allowance(@alice)
  end

  test "a club isn't proven by members alone, or by one writer" do
    add_member(@club, create_user(name: "Cleo"))
    assert_not @club.proven?
    issue = current_issue_for(@club)
    create_answer(@club.active_members.first, question_for(issue), content: "Just me")
    issue.update_column(:sent_at, Time.current)
    assert_not @club.reload.proven?
  end

  test "an admin can set someone's club limit" do
    2.times { |i| create_club(owner: @alice, title: "More #{i}") }
    @alice.update!(club_limit: 5)
    assert @alice.can_create_club?
  end

  # Invitations

  test "until a club is proven, open invitations across all your clubs stay under 25" do
    other = create_club(owner: @alice, title: "Second")
    InviteLimits::MAX_PENDING_UNPROVEN.times do |i|
      club = i.even? ? @club : other
      club.members.create!(user: create_user, display_name: "P#{i}", invited_by: @alice, activated_at: nil)
    end
    sign_in_as @alice
    assert_no_difference "Member.count" do
      invite(other, "one.more@example.com")
    end
    assert_match "invitations waiting to be accepted", flash[:alert].to_s
  end

  test "invitations mostly ignored for a week are held: saved, not sent, and we're told" do
    InviteLimits::HOLD_MIN_INVITES.times do |i|
      club = create_club(owner: create_user, title: "Old #{i}")
      club.members.create!(user: create_user, display_name: "Old #{i}", invited_by: @alice, activated_at: nil,
                           created_at: 8.days.ago, invitation_sent_at: 8.days.ago)
    end
    with_admin_emails("admin@example.com") do
      sign_in_as @alice
      assert_enqueued_emails 1 do # the admin's note, not the invitation
        invite(@club, "held@example.com")
      end
    end
    held = @club.members.joins(:user).find_by(users: { email: "held@example.com" })
    assert held.invitation_held_at
    assert_nil held.invitation_sent_at
    assert @alice.reload.invites_held?
    assert_match "once we've had a quick look", flash[:notice].to_s
  end

  test "an admin can release held invitations" do
    held = @club.members.create!(user: create_user(email: "held@example.com"), display_name: "Held",
                                 invited_by: @alice, activated_at: nil, invitation_held_at: Time.current)
    @alice.update!(invites_held_at: Time.current)
    assert_enqueued_emails 1 do
      MemberInvitation.release_held(@alice)
    end
    assert_nil held.reload.invitation_held_at
    assert held.invitation_sent_at
    assert_not @alice.reload.invites_held?
    assert_not InviteLimits.hold?(@alice), "a release starts the count again"
  end

  # Form guard

  test "sign-up refuses a post without the form's timestamp" do
    assert_no_difference "User.count" do
      post sign_up_path, params: { name: "Bot", email: "bot@example.com", password: "password123456",
                                   password_confirmation: "password123456", form_started: "" }
    end
    assert_response :see_other
  end

  test "sign-up refuses a filled honeypot" do
    assert_no_difference "User.count" do
      post sign_up_path, params: { name: "Bot", email: "bot@example.com", password: "password123456",
                                   password_confirmation: "password123456",
                                   form_started: FormGuard.token(1.minute.ago), favorite_color: "blue" }
    end
  end

  test "sign-up refuses a form sent back within two seconds" do
    assert_no_difference "User.count" do
      post sign_up_path, params: { name: "Bot", email: "bot@example.com", password: "password123456",
                                   password_confirmation: "password123456", form_started: FormGuard.token }
    end
  end

  test "the guarded forms carry the timestamp and the honeypot" do
    get sign_up_path
    assert_select "input[type=hidden][name=form_started]"
    assert_select ".sr-only input[name=favorite_color][tabindex='-1']"
    sign_in_as @alice
    get new_club_path
    assert_select "input[name=form_started]"
    get club_members_path(@club, invite: 1)
    assert_select "#new_member_form input[name=form_started]"
  end

  test "sign-up turns away throwaway inboxes" do
    assert_no_difference "User.count" do
      post sign_up_path, params: { name: "Temp", email: "someone@mailinator.com", password: "password123456",
                                   password_confirmation: "password123456" }
    end
    assert_response :unprocessable_entity
    assert DisposableEmail.match?("x@sub.yopmail.com")
    assert_not DisposableEmail.match?("x@gmail.com")
  end

  # No API

  test "clubs no longer answer JSON" do
    sign_in_as @alice
    get clubs_path(format: :json)
    assert_not response.successful?
  end
end
