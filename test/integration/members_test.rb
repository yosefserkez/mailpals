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
    # Inviting lives in the Admin tools at the bottom, once: folded, open when a link asks.
    assert_select "details[data-admin-tools]:not([open]) #invite"
    assert_select "details[data-admin-tools] a.menu-item", text: "Invite people", count: 0
    assert_select "[data-admin-panel]", count: 0
    get club_members_path(@club, invite: 1)
    assert_select "details[data-admin-tools][open] #invite" do
      assert_select "input[readonly][value=?]", @club.invite_code_url
      assert_select "#new-member-modal"
      assert_select "button.whitespace-nowrap", "Copy"
    end
  end

  test "a club that's just you opens the invite section" do
    @bob_member.destroy
    sign_in_as @alice
    get club_members_path(@club)
    assert_select "details[data-admin-tools][open] #invite"
  end

  test "other club pages link to inviting from the Admin tools" do
    sign_in_as @alice
    get club_issues_path(@club)
    assert_select "details[data-admin-tools] a.menu-item[href=?]", club_members_path(@club, invite: 1, anchor: "invite")
  end

  test "members index for plain member hides management" do
    sign_in_as @bob
    get club_members_path(@club)
    assert_response :success
    assert_select "#members-table-body"
    assert_select "input[readonly]", count: 0
    assert_select "[data-admin-tools]", count: 0
  end

  test "owner invites a member who starts pending" do
    sign_in_as @alice
    assert_difference [ "User.count", "@club.members.count" ], 1 do
      assert_enqueued_emails 1 do
        post club_members_path(@club), params: { member: { display_name: "Eve New", user_email: "eve@example.com", role: "member" } }
      end
    end
    assert_redirected_to club_members_url(@club)
    eve = User.find_by(email: "eve@example.com")
    member = @club.membership(eve)
    assert_not member.active?
    assert_not eve.member_of?(@club)
    assert_equal @alice, member.invited_by
    assert member.invitation_sent_at.present?
  end

  test "member updates their display name" do
    sign_in_as @bob
    patch club_member_path(@club, @bob_member), params: { member: { display_name: "Bobby" } }, as: :turbo_stream
    assert_response :success
    assert_equal "Bobby", @bob_member.reload.display_name
  end

  test "an admin can make a member an admin, with one toast" do
    carol = add_member(@club, users(:carol))
    @bob_member.update!(role: :admin)
    sign_in_as @bob
    patch club_member_path(@club, carol), params: { member: { role: "admin" } }, as: :turbo_stream
    assert_response :success
    assert_equal "admin", carol.reload.role
    assert_select "turbo-stream[target=flash] template", text: /updated/
    assert_no_match "can't", response.body
  end

  test "a refused role change saves nothing and says only why" do
    @bob_member.update!(role: :admin)
    sign_in_as @bob
    patch club_member_path(@club, @bob_member), params: { member: { role: "owner", display_name: "Boss" } }, as: :turbo_stream
    assert_response :success
    assert_equal [ "admin", "Bob Member" ], [ @bob_member.reload.role, @bob_member.display_name ]
    assert_match "Only an owner can make someone an owner.", response.body
    assert_no_match "updated", response.body
  end

  test "a member can't promote themselves" do
    sign_in_as @bob
    patch club_member_path(@club, @bob_member), params: { member: { role: "admin" } }, as: :turbo_stream
    assert_equal "member", @bob_member.reload.role
    assert_no_match "updated", response.body
  end

  test "an admin can't change an owner's role" do
    @bob_member.update!(role: :admin)
    sign_in_as @bob
    owner = @club.membership(@alice)
    patch club_member_path(@club, owner), params: { member: { role: "member" } }, as: :turbo_stream
    assert_equal "owner", owner.reload.role
    assert_match(/Only an owner can change an owner(&#39;|')s role\./, response.body)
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

  test "invite error re-renders the form with the error" do
    sign_in_as @alice
    assert_no_difference [ "User.count", "Member.count" ] do
      assert_no_enqueued_emails do
        post club_members_path(@club), params: { member: { display_name: "Win at prize.com/now", user_email: "eve@example.com", role: "member" } },
                                       as: :turbo_stream
      end
    end
    assert_response :unprocessable_entity
    assert_select "turbo-stream[action=update][target=new_member_form]" do
      assert_select "template", /Display name can(&#39;|')t contain links/
    end
    assert_select "turbo-stream[target=flash]"
  end

  test "invite limit shows a clear error" do
    @club.update!(member_limit: 100) # past the member cap, to reach the pending cap
    sign_in_as @alice
    InviteLimits::MAX_PENDING_PER_CLUB.times { |i| add_member(@club, create_user(email: "p#{i}@example.com"), active: false) }
    assert_no_difference "Member.count" do
      post club_members_path(@club), params: { member: { display_name: "Eve", user_email: "eve@example.com", role: "member" } }, as: :turbo_stream
    end
    assert_response :unprocessable_entity
    assert_match "open invitations", response.body
  end

  test "unverified owner can't invite" do
    @alice.update_column(:verified, false)
    sign_in_as @alice
    assert_no_difference "Member.count" do
      post club_members_path(@club), params: { member: { display_name: "Eve", user_email: "eve@example.com", role: "member" } }
    end
    assert_redirected_to edit_identity_email_path
  end

  test "plain member can't resend invitations" do
    carol_member = add_member(@club, users(:carol), active: false)
    sign_in_as @bob
    assert_no_enqueued_emails do
      post resend_invitation_club_member_path(@club, carol_member)
    end
    assert_equal "You can't do that here. Ask the club owner if you need access.", flash[:alert]
  end

  test "resend only works for pending members, once per hour" do
    carol_member = add_member(@club, users(:carol), active: false)
    sign_in_as @alice

    assert_no_enqueued_emails do
      post resend_invitation_club_member_path(@club, @bob_member)
    end
    assert_match "already joined", flash[:alert]

    assert_enqueued_emails 1 do
      post resend_invitation_club_member_path(@club, carol_member)
    end
    assert_equal "Invitation resent.", flash[:notice]

    assert_no_enqueued_emails do
      post resend_invitation_club_member_path(@club, carol_member)
    end
    assert_match "less than an hour ago", flash[:alert]

    travel 61.minutes do
      sign_in_as @alice
      assert_enqueued_emails 1 do
        post resend_invitation_club_member_path(@club, carol_member)
      end
    end
  end

  test "pending admin invitee can't manage the club" do
    carol = users(:carol)
    add_member(@club, carol, role: :admin, active: false)
    sign_in_as carol
    get edit_club_path(@club)
    assert_redirected_to root_path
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

  test "accept without an invitation is not found" do
    sign_in_as users(:carol)
    post accept_invitation_path(@club)
    assert_response :not_found
  end

  test "new invitee sets a password from the email, is verified, and accepts" do
    sign_in_as @alice
    post club_members_path(@club), params: { member: { display_name: "Eve New", user_email: "eve@example.com", role: "member" } }
    delete session_path(@alice.sessions.last)

    eve = User.find_by!(email: "eve@example.com")
    assert_not eve.verified?
    sid = eve.generate_token_for(:invitation)

    travel 2.days do
      get edit_identity_password_reset_path(sid: sid)
      assert_response :success
      patch identity_password_reset_path, params: { sid: sid, password: "evepass123", password_confirmation: "evepass123" }
      assert_redirected_to clubs_path
    end
    assert eve.reload.verified?

    # The link proved the address, so she's signed in. Joining is still her call.
    assert_not eve.member_of?(@club)
    get clubs_path
    assert_select "form[action=?]", accept_invitation_path(@club)

    post accept_invitation_path(@club)
    assert eve.member_of?(@club)
  end
end
