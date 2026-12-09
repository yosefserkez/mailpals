require "test_helper"

class MembersTest < ActionDispatch::IntegrationTest
  setup do
    @alice = users(:alice)
    @bob = users(:bob)
    @club = create_club(owner: @alice, title: "Alice's Club")
    @bob_member = add_member(@club, @bob)
  end

  test "members index for owner shows invite link and add form" do
    sign_in_as @alice
    get club_members_path(@club)
    assert_response :success
    assert_select "#members-table-body" do
      assert_select "##{ActionView::RecordIdentifier.dom_id(@bob_member)}", /bob@example.com/
    end
    assert_select "input[readonly][value=?]", @club.invite_code_url
    assert_select "#new-member-modal"
  end

  test "members index for plain member hides management" do
    sign_in_as @bob
    get club_members_path(@club)
    assert_response :success
    assert_select "#members-table-body"
    assert_select "input[readonly]", count: 0
  end

  test "owner adds a member and an invitation is enqueued" do
    sign_in_as @alice
    assert_difference [ "User.count", "@club.members.count" ], 1 do
      assert_enqueued_emails 1 do
        post club_members_path(@club), params: { member: { display_name: "Eve New", user_email: "eve@example.com", role: "member" } }
      end
    end
    assert_redirected_to club_members_url(@club)
    assert User.find_by(email: "eve@example.com").member_of?(@club)
  end

  test "member updates their display name" do
    sign_in_as @bob
    patch club_member_path(@club, @bob_member), params: { member: { display_name: "Bobby" } }, as: :turbo_stream
    assert_response :success
    assert_equal "Bobby", @bob_member.reload.display_name
  end

  test "accept and deny invitation" do
    carol = users(:carol)
    member = add_member(@club, carol, active: false)
    sign_in_as carol

    post accept_invitation_path(@club)
    assert_redirected_to clubs_path
    assert member.reload.active?

    delete deny_invitation_path(@club)
    assert_redirected_to clubs_path
    assert_not Member.exists?(member.id)
  end

  test "unsubscribe page works without sign in" do
    token = @bob_member.generate_token_for(:club_unsubscribe)
    get unsubscribe_club_path(token: token)
    assert_response :success
    assert_select "h1", "Unsubscribe from Alice's Club"
    assert_select "form[action=?]", unsubscribe_club_path(token: token)
  end

  test "process unsubscribe removes the membership" do
    token = @bob_member.generate_token_for(:club_unsubscribe)
    delete process_unsubscribe_path(token: token)
    assert_redirected_to root_path
    assert_not Member.exists?(@bob_member.id)
  end

  test "owner removes a member" do
    sign_in_as @alice
    delete club_member_path(@club, @bob_member), as: :turbo_stream
    assert_response :success
    assert_not Member.exists?(@bob_member.id)
  end

  test "outsider can't remove members" do
    sign_in_as users(:carol)
    delete club_member_path(@club, @bob_member)
    assert_redirected_to root_path
    delete club_member_path(@club, @club.membership(@alice))
    assert_redirected_to root_path
    assert Member.exists?(@bob_member.id)
    assert @alice.reload.owner_of?(@club)
  end

  test "plain member can't remove another member" do
    sign_in_as @bob
    carol_member = add_member(@club, users(:carol))
    delete club_member_path(@club, carol_member)
    assert_redirected_to root_path
    assert Member.exists?(carol_member.id)
  end

  test "admin can't remove the owner" do
    @bob_member.update!(role: :admin)
    sign_in_as @bob
    delete club_member_path(@club, @club.membership(@alice))
    assert_redirected_to root_path
    assert @alice.reload.owner_of?(@club)
  end

  test "member can't be removed through another club" do
    carol_club = create_club(owner: users(:carol), title: "Carol's Club")
    sign_in_as users(:carol)
    delete club_member_path(carol_club, @bob_member)
    assert_response :not_found
    assert Member.exists?(@bob_member.id)
  end

  test "outsider can't list, show or edit members" do
    sign_in_as users(:carol)
    get club_members_path(@club)
    assert_redirected_to root_path
    get club_member_path(@club, @bob_member)
    assert_redirected_to root_path
    get edit_club_member_path(@club, @bob_member)
    assert_redirected_to root_path
  end

  test "member show lists the club for a member" do
    sign_in_as @bob
    get club_member_path(@club, @bob_member)
    assert_response :success
    assert_select "#members-table-body"
  end

  test "admin can't add an owner" do
    @bob_member.update!(role: :admin)
    sign_in_as @bob
    post club_members_path(@club), params: { member: { display_name: "Sock Puppet", user_email: "sock@example.com", role: "owner" } }
    assert_redirected_to club_members_url(@club)
    assert_equal "member", @club.members.joins(:user).find_by!(users: { email: "sock@example.com" }).role
  end

  test "admin can add another admin" do
    @bob_member.update!(role: :admin)
    sign_in_as @bob
    post club_members_path(@club), params: { member: { display_name: "Helper", user_email: "helper@example.com", role: "admin" } }
    assert_equal "admin", @club.members.joins(:user).find_by!(users: { email: "helper@example.com" }).role
  end

  test "owner can add a co-owner" do
    sign_in_as @alice
    post club_members_path(@club), params: { member: { display_name: "Co Owner", user_email: "co@example.com", role: "owner" } }
    assert_equal "owner", @club.members.joins(:user).find_by!(users: { email: "co@example.com" }).role
  end

  test "unknown role falls back to member" do
    sign_in_as @alice
    post club_members_path(@club), params: { member: { display_name: "Odd", user_email: "odd@example.com", role: "superuser" } }
    assert_equal "member", @club.members.joins(:user).find_by!(users: { email: "odd@example.com" }).role
  end

  test "unverified owner can't invite" do
    @alice.update_column(:verified, false)
    sign_in_as @alice
    assert_no_difference "Member.count" do
      post club_members_path(@club), params: { member: { display_name: "Eve", user_email: "eve@example.com", role: "member" } }
    end
    assert_redirected_to edit_identity_email_path
  end

  test "unverified invitee must verify before accepting" do
    carol = users(:carol)
    carol.update_column(:verified, false)
    member = add_member(@club, carol, active: false)
    sign_in_as carol
    post accept_invitation_path(@club)
    assert_redirected_to edit_identity_email_path
    assert_not member.reload.active?
  end
end
