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
end
