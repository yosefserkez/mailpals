require "test_helper"

class ClubsTest < ActionDispatch::IntegrationTest
  setup do
    @alice = users(:alice)
    @bob = users(:bob)
    @club = create_club(owner: @alice, title: "Alice's Club")
    add_member(@club, @bob)
  end

  test "index lists each club on a line that opens it, with a count that opens its next question" do
    sign_in_as @bob
    get clubs_path
    assert_response :success
    issue = current_issue_for(@club)
    first = UpNext.new(@bob).first_in(issue)
    assert_select "#clubs-list ##{ActionView::RecordIdentifier.dom_id(@club)}" do
      assert_select "a[href=?]", club_issues_path(@club) do
        assert_select "strong", "Alice's Club"
        assert_select "span", text: /\AGoes out .+ · #{Regexp.escape(issue.title)}\z/
      end
      assert_select "a[href=?]", clubs_path(question: first.id, anchor: "up-next"), text: /\A\d+\u00A0to answer\z/
      assert_select "a[href=?]", edit_club_path(@club), count: 0
    end
  end

  test "a club's admin tools fold away at the bottom, and members don't see them" do
    sign_in_as @alice
    get club_issues_path(@club)
    assert_select "details[data-admin-tools]:not([open])" do
      assert_select "summary", /Admin tools/
      assert_select "a[href=?]", edit_club_path(@club), text: "Club settings"
    end
    # Nothing admin sits by the title, and every member sees the same tabs.
    assert_select "h1 + [data-admin-tools]", count: 0
    assert_select "nav a[href=?]", edit_club_path(@club), count: 0

    sign_in_as @bob
    get club_issues_path(@club)
    assert_select "[data-admin-tools]", count: 0
    assert_select "a[href=?]", edit_club_path(@club), count: 0
  end

  test "a club line has no menu: the club page has its tabs" do
    sign_in_as @alice
    get clubs_path
    assert_select "##{ActionView::RecordIdentifier.dom_id(@club)} details", count: 0
    assert_select "##{ActionView::RecordIdentifier.dom_id(@club)} a[href=?]", edit_club_path(@club), count: 0
  end

  test "home features the newest newsletter, and the club page its own" do
    issue = current_issue_for(@club)
    create_answer(@club.membership(@alice), question_for(issue), content: "Hello")
    issue.update_columns(sent_at: 1.day.ago)

    sign_in_as @bob
    get clubs_path
    assert_select "#just-out [data-just-out-latest]" do
      assert_select "a[href=?]", club_issues_path(@club), text: "Alice's Club"
      assert_select "a[href=?]", club_issue_path(@club, issue), text: issue.title
      assert_select "p", text: issue.deliver_at.in_time_zone(@club.timezone).strftime("%B %-d, %Y")
      assert_select "p", text: "1 answer from #{@club.membership(@alice).first_name}."
      assert_select "[data-glimpse] p", text: "“Hello”"
      assert_select "a.button[href=?]", club_issue_path(@club, issue), text: "Read it"
    end

    get club_issues_path(@club)
    assert_select "#past-issues [data-glimpse]", text: /Hello/
    assert_select "#just-out [data-just-out-latest]" do
      assert_select "a[href=?]", club_issue_path(@club, issue), text: issue.title
      assert_select "a[href=?]", club_issues_path(@club), count: 0
    end
  end

  test "no Just out before a newsletter has gone out" do
    sign_in_as @bob
    get clubs_path
    assert_select "#just-out", count: 0
  end

  test "clubs whose issue goes out today get their own heading" do
    current_issue_for(@club).update_columns(deliver_at: Time.use_zone(@bob.timezone) { Time.zone.now.end_of_day - 1.minute })
    later = create_club(owner: @bob, title: "Later Club")
    current_issue_for(later).update_columns(deliver_at: 3.days.from_now)
    sign_in_as @bob
    get clubs_path
    assert_select "#clubs-list [data-going-out-today] [data-club-line]", count: 1, text: /Alice's Club.*Goes out today at/m
    assert_select "#clubs-list h2", text: "Going out today"
    assert_select "#clubs-list h2", text: "Your clubs"
  end

  test "a club line says answered once every question has a real answer" do
    issue = current_issue_for(@club)
    UpNext.new(@bob).cards.each { |card| create_answer(@club.membership(@bob), card.question) }
    sign_in_as @bob
    get clubs_path
    assert_select "##{ActionView::RecordIdentifier.dom_id(@club)}", text: /Goes out .+ · #{Regexp.escape(issue.title)}.*✓\u00A0Answered/m
  end

  test "clubs with an open issue come first, soonest first, then the rest, then paused ones folded away" do
    later = create_club(owner: @bob, title: "Later Club")
    soon = create_club(owner: @bob, title: "Soon Club")
    quiet = create_club(owner: @bob, title: "Quiet Club")
    paused = create_club(owner: @bob, title: "Paused Club")
    current_issue_for(later).update_columns(deliver_at: 6.days.from_now)
    current_issue_for(@club).update_columns(deliver_at: 4.days.from_now)
    current_issue_for(soon).update_columns(deliver_at: 1.day.from_now)
    current_issue_for(quiet).update_columns(open_at: 1.day.from_now)
    paused.update!(active: false)

    sign_in_as @bob
    get clubs_path
    titles = css_select("#clubs-list [data-club-line] strong").map(&:text)
    assert_equal [ "Soon Club", "Alice's Club", "Later Club", "Quiet Club", "Paused Club" ], titles
    assert_select "#clubs-list details:not([open]) [data-club-line]", count: 1, text: /Paused Club.*Paused/m
  end

  test "creating a club is a button under the list" do
    sign_in_as @alice
    get clubs_path
    assert_select "#clubs-list a.button[href=?]", new_club_path, text: "Create a club"
  end

  test "the sort menu is gone" do
    sign_in_as @alice
    get clubs_path
    assert_select "select[name=sort_by]", count: 0
  end

  test "index shows an empty state for a user with no clubs" do
    sign_in_as users(:carol)
    get clubs_path
    assert_response :success
    assert_select "p", "No clubs yet"
  end

  test "index shows pending invitation for an inactive member" do
    carol = users(:carol)
    add_member(@club, carol, active: false)
    sign_in_as carol
    get clubs_path
    assert_response :success
    assert_select "#pending-invites form[action=?]", accept_invitation_path(@club)
    assert_select "#pending-invites ~ #clubs-list", count: 1
  end

  test "show redirects to the club issues" do
    sign_in_as @alice
    get club_path(@club)
    assert_redirected_to club_issues_path(@club)
  end

  test "new club form" do
    sign_in_as @alice
    get new_club_path
    assert_response :success
    assert_select "form[action=?]", clubs_path do
      assert_select "input[name='club[title]']"
      assert_select "button[type=submit]", "Create Club"
    end
  end

  test "edit club form for owner" do
    sign_in_as @alice
    get edit_club_path(@club)
    assert_response :success
    assert_select "form[action=?]", club_path(@club)
    assert_select "#delete-club-modal"
  end

  test "edit club is not allowed for a plain member" do
    sign_in_as @bob
    get edit_club_path(@club)
    assert_redirected_to root_path
    assert_equal "You can't do that here. Ask the club owner if you need access.", flash[:alert]
  end

  test "create club" do
    sign_in_as @alice
    assert_difference "Club.count", 1 do
      assert_enqueued_jobs 2, only: IssueDeliveryJob do
        post clubs_path, params: { club: {
          title: "New Club", timezone: "UTC", default_number_questions: 2,
          delivery_frequency: 7, delivery_time: 12, delivery_day: 3, sections: %w[questions photo_wall]
        } }
      end
    end
    club = Club.last
    assert_redirected_to club_url(club)
    assert club.is_owner?(@alice)
    assert_equal 2, club.issues.count
  end

  test "create club with invalid params" do
    sign_in_as @alice
    assert_no_difference "Club.count" do
      post clubs_path, params: { club: { title: "", timezone: "UTC" } }
    end
    assert_response :unprocessable_entity
  end

  test "update club title" do
    sign_in_as @alice
    patch club_path(@club), params: { club: { title: "Renamed" } }
    assert_redirected_to edit_club_url(@club)
    assert_equal "Renamed", @club.reload.title
  end

  test "update club delivery schedule reschedules issues" do
    sign_in_as @alice
    patch club_path(@club), params: { club: { delivery_frequency: 7 } }
    assert_redirected_to edit_club_url(@club)
    assert_equal 7, @club.reload.delivery_frequency
  end

  test "an owner pause from settings is recorded as the owner's" do
    sign_in_as @alice
    patch club_path(@club), params: { club: { active: "0" } }
    assert_equal "owner", @club.reload.pause_reason
  end

  test "an owner cannot lift an admin suspension from settings" do
    @club.suspend_by_admin
    @club.update!(active: false)
    sign_in_as @alice

    patch club_path(@club), params: { club: { active: "1" } }
    assert_response :unprocessable_entity
    @club.reload
    assert @club.inactive?
    assert_equal "admin", @club.pause_reason
    assert_empty @club.issues.unsent

    get edit_club_path(@club)
    assert_match "MailPals paused this club", response.body
    assert_no_match "Activate Club", response.body
  end

  test "settings explain a club that paused itself from inactivity" do
    @club.pause_for_inactivity!
    sign_in_as @alice
    get edit_club_path(@club)
    assert_response :success
    assert_match "fell asleep", response.body
  end

  test "update club via turbo stream" do
    sign_in_as @alice
    patch club_path(@club), params: { club: { title: "Streamed" } }, as: :turbo_stream
    assert_response :success
    assert_equal "text/vnd.turbo-stream.html", response.media_type
    assert_select "turbo-stream[action=replace][target=club_form]"
  end

  test "destroy club" do
    sign_in_as @alice
    assert_difference "Club.count", -1 do
      delete club_path(@club)
    end
    assert_redirected_to clubs_url
  end

  test "join link shows a confirmation page and changes nothing" do
    carol = users(:carol)
    sign_in_as carol
    assert_no_difference "Member.count" do
      get join_by_code_path(invite_code: @club.invite_code)
    end
    assert_response :success
    assert_select "h1", "Join Alice's Club"
    assert_select "form[action=?][method=post]", join_by_code_path(invite_code: @club.invite_code)
  end

  test "join by invite code" do
    carol = users(:carol)
    sign_in_as carol
    assert_difference "@club.members.count", 1 do
      post join_by_code_path(invite_code: @club.invite_code)
    end
    assert_redirected_to club_url(@club)
    assert carol.member_of?(@club)
    assert_nil @club.membership(carol).invited_by
  end

  test "join by invite code twice fails gracefully" do
    sign_in_as @bob
    assert_no_difference "Member.count" do
      post join_by_code_path(invite_code: @club.invite_code)
    end
    assert_redirected_to club_url(@club)
  end

  test "join by invite code activates a pending invitation" do
    carol = users(:carol)
    member = add_member(@club, carol, active: false)
    sign_in_as carol
    assert_no_difference "Member.count" do
      post join_by_code_path(invite_code: @club.invite_code)
    end
    assert member.reload.active?
  end

  test "unverified user can't join or create a club" do
    carol = users(:carol)
    carol.update_column(:verified, false)
    sign_in_as carol

    get join_by_code_path(invite_code: @club.invite_code)
    assert_redirected_to edit_identity_email_path
    assert_no_difference "Member.count" do
      post join_by_code_path(invite_code: @club.invite_code)
    end
    assert_redirected_to edit_identity_email_path

    assert_no_difference "Club.count" do
      post clubs_path, params: { club: { title: "Nope", timezone: "UTC" } }
    end
    assert_redirected_to edit_identity_email_path
    follow_redirect!
    assert_match "Verify your email to continue", response.body
    assert_select "form[action=?]", identity_email_verification_path
  end

  test "club title rejects links and long text" do
    sign_in_as @alice
    [ "Poshmark: track your parcel at poshmark-ship.com/x", "Call 555-123-4567", "x" * 61 ].each do |title|
      assert_no_difference "Club.count" do
        post clubs_path, params: { club: { title: title, timezone: "UTC" } }
      end
      assert_response :unprocessable_entity
    end
  end

  test "club create is rate limited" do
    @alice.update!(club_limit: 20) # past the club allowance, to reach the rate limit
    sign_in_as @alice
    5.times { post clubs_path, params: { club: { title: "Club", timezone: "UTC" } } }
    post clubs_path, params: { club: { title: "One too many", timezone: "UTC" } }
    assert_response :too_many_requests
  end

  test "the waiting list is gone: Up next covers it, and the badge still counts" do
    sign_in_as @bob
    get clubs_path
    assert_select "#awaiting-answer", count: 0
    assert_select "[data-controller='app-badge'][data-app-badge-count-value='1']"
  end

  test "home has no app section: the app lives in the menu and Account settings" do
    sign_in_as @bob
    get clubs_path
    assert_select "#helpful-bits", count: 0
    assert_select "#account-menu a[href=?][data-app-offer]", account_path(anchor: "app"), text: /Add to home screen/
  end

  test "the menu stops offering the app once the member has opened it" do
    @bob.update!(app_last_opened_at: Time.current)
    sign_in_as @bob
    get clubs_path
    assert_select "#account-menu [data-app-offer]", count: 0
    assert_select "#account-menu a[href=?]", account_path
  end

  test "Account settings holds the app: the install offer and the steps for each phone" do
    sign_in_as @bob
    get account_path
    assert_select "#app h2", text: /The app/
    assert_select "#app #install-banner[hidden] button", "Add to home screen"
    assert_select "#app dt", "iPhone and iPad"
    assert_select "#app dt", "Android"
  end

  test "Account settings says the app is on the home screen once it's been opened" do
    @bob.update!(app_last_opened_at: Time.current)
    sign_in_as @bob
    get account_path
    assert_select "#app", text: /MailPals is on your home screen/
    assert_select "#app #install-banner", count: 0
  end

  test "the install offer stays off the answer form and the issue page" do
    issue = current_issue_for(@club)
    sign_in_as @bob
    get club_issue_new_reply_path(@club, issue)
    assert_select "#install-banner", count: 0
    assert_select "#tip", count: 0
    get club_issue_path(@club, issue)
    assert_select "#install-banner", count: 0
    assert_select "#tip", count: 0
  end

  test "Account settings shows the nudge toggle only when push is on" do
    sign_in_as @bob
    get account_path
    assert_select "#push-toggle", count: 0

    with_web_push do
      get account_path
      assert_select "#app #push-toggle[data-push-public-key-value=?]", PushSubscription.public_key
    end
  end
end
