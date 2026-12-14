require "test_helper"

# The club's scrapbook: turning the pages of sent issues, the club page, photos, answers,
# and club records.
class ScrapbookPagesTest < ActionDispatch::IntegrationTest
  PNG_BYTES = "\x89PNG\r\n\x1A\n".b + ("\0" * 32)

  setup do
    @alice = users(:alice)
    @bob = users(:bob)
    @club = create_club(owner: @alice, title: "Alice's Club")
    @alice_member = @club.membership(@alice)
    @bob_member = add_member(@club, @bob)
    @first, @second = @club.issues.order(:deliver_at).first(2)
    create_answer(@bob_member, question_for(@first), content: "Bob's first page")
    @photo_answer = photo_answer(@bob_member, @first)
    @first.update_column(:sent_at, 3.days.ago)
    create_answer(@alice_member, question_for(@second), content: "Alice's second page")
    @second.update_column(:sent_at, 1.day.ago)
    @open = @club.generate_issue(Time.current - 1.hour, 1.week.from_now)
  end

  test "a sent issue turns to the older and newer issue" do
    sign_in_as @bob
    get club_issue_path(@club, @second)
    assert_response :success
    assert_select "[data-controller=page-flip]"
    assert_select "a[rel=prev][href=?][data-page-flip-target=older]", club_issue_path(@club, @first)
    assert_select "a[rel=next]", count: 0
    assert_select "span", "The latest issue"
    assert_select "span", text: /Page \d+ of/, count: 0

    get club_issue_path(@club, @first)
    assert_select "a[rel=next][href=?]", club_issue_path(@club, @second)
    assert_select "span", "The first issue"
  end

  test "an open issue's preview has no pages to turn" do
    sign_in_as @alice
    get club_issue_path(@club, @open)
    assert_response :success
    assert_select "[data-controller=page-flip]", count: 0
  end

  test "an issue nobody answered is a blank page" do
    quiet = @club.generate_issue(2.weeks.from_now, 3.weeks.from_now)
    quiet.update_column(:sent_at, Time.current)
    sign_in_as @bob
    get club_issue_path(@club, quiet)
    assert_select "[data-blank-page]", text: "Nobody wrote in this one."
  end

  test "a past page leaves out sections nobody wrote in" do
    sign_in_as @bob
    get club_issue_path(@club, @first)
    assert_select "h2", text: I18n.t("clubs.sections.photo_wall.title")
    assert_select "h2", text: I18n.t("clubs.sections.shout_outs.title"), count: 0
  end

  test "admins find their tools on a sent issue, members don't" do
    sign_in_as @alice
    get club_issue_path(@club, @first)
    assert_select "[data-admin-tools]"
    sign_in_as @bob
    get club_issue_path(@club, @first)
    assert_select "[data-admin-tools]", count: 0
  end

  test "the club page lists the open issue once and the past issues as pages" do
    sign_in_as @bob
    get club_issues_path(@club)
    assert_response :success
    assert_select "##{ActionView::RecordIdentifier.dom_id(@open)}", count: 1
    assert_select "#past-issues li", count: 2
    assert_select "#past-issues li:first-of-type a[href=?]", club_issue_path(@club, @second)
    assert_select "##{ActionView::RecordIdentifier.dom_id(@first)}", text: /2 answers · 1 photo/

    get club_issues_path(@club, order: "oldest")
    assert_select "#past-issues li:first-of-type a[href=?]", club_issue_path(@club, @first)
  end

  test "the club's name and tabs stick to the top of every club page" do
    sign_in_as @bob
    [ club_issues_path(@club), club_photos_path(@club), club_answers_path(@club), club_members_path(@club) ].each do |path|
      get path
      assert_select "h1", @club.title
      assert_select "[data-club-bar][data-controller=sticky] .club-bar-name", @club.title
      assert_select "[data-club-bar] nav a", count: 4
    end
  end

  test "a cover with more photos than it shows ends in a little pile that says how many more" do
    sign_in_as @bob
    get club_issues_path(@club)
    assert_select "[data-more-photos]", count: 0, message: "one photo: nothing more to say"

    @first.update_column(:sent_at, nil) # a sent issue's answers are final; add these as if before
    4.times { |i| @photo_answer.images.attach(io: StringIO.new(PNG_BYTES), filename: "more#{i}.png", content_type: "image/png") }
    @first.update_column(:sent_at, 3.days.ago)
    get club_issues_path(@club)
    # Five photos (an answer's most), four on each cover: the last is a pile tagged "+1",
    # with the fifth peeking out behind it.
    assert_select "##{ActionView::RecordIdentifier.dom_id(@first)} [data-photo-stack]", count: 1 do
      assert_select "img", count: 2
      assert_select "[data-more-photos]", text: /\+1/
    end
    assert_select "[data-just-out-cover] [data-photo-stack] [data-more-photos]", text: /\+1/
  end

  test "an issue ends with the next issue's date, the club's name in italics" do
    sign_in_as @bob
    get club_issue_path(@club, @second)
    assert_select "cite", @club.title
    # The date is its own line, so a long club name never splits it.
    date = @club.upcoming_issue.deliver_at.strftime("%B %-d, %Y")
    assert_select "[data-next-issue] strong.block.whitespace-nowrap", date
  end

  test "club records show on the club page" do
    sign_in_as @alice
    get club_issues_path(@club)
    assert_select "[data-club-records]" do
      assert_select "[data-record=answers] a[href=?]", club_answers_path(@club, member_id: @bob_member.id), text: "Bob Member"
      assert_select "[data-record=photos]", /1 photo/
    end
    assert_select "[data-my-record]", /You: 1 answer/
  end

  test "an owner can turn club records off" do
    sign_in_as @alice
    patch club_path(@club), params: { club: { show_stats: "0" } }
    assert_not @club.reload.show_stats?
    get club_issues_path(@club)
    assert_select "[data-club-records]", count: 0
  end

  test "a member can't turn club records off" do
    sign_in_as @bob
    patch club_path(@club), params: { club: { show_stats: "0" } }
    assert @club.reload.show_stats?
  end

  test "the settings page has the club records switch" do
    sign_in_as @alice
    get edit_club_path(@club)
    assert_select "input[type=checkbox][name=?]", "club[show_stats]"
  end

  test "photos show every photo from sent issues" do
    sign_in_as @alice
    get club_photos_path(@club)
    assert_response :success
    assert_select "[data-photo-issue=?] a[href=?]", @first.id.to_s, club_issue_path(@club, @first), text: @first.title
    assert_select "[data-photo-issue=?] button[data-action='photo-viewer#open'][data-photo-link=?]", @first.id.to_s,
                  club_issue_path(@club, @first, anchor: "answer-#{@photo_answer.id}")
    assert_select "[data-photo-issue] li a", count: 0
    assert_select "nav a", text: "Photos"
  end

  test "answers can be read one member at a time" do
    sign_in_as @alice
    get club_answers_path(@club)
    assert_response :success
    assert_select "[data-answers-issue]", count: 2
    assert_match "Alice's second page", response.body

    get club_answers_path(@club, member_id: @bob_member.id)
    assert_select "[data-answers-issue]", count: 1
    assert_select "[data-filters] select[name=member_id] option[selected][value=?]", @bob_member.id.to_s, text: "Bob Member"
    assert_select "[data-filters] select[name=member_id] option[value='']", text: "Everyone"
    assert_select "[data-filters] a[href=?]", club_answers_path(@club), text: /Bob Member/
    assert_match "Bob's first page", response.body
    assert_no_match "Alice's second page", response.body
  end

  test "answers can be read one section at a time, with a pill for each filter" do
    sign_in_as @alice
    get club_answers_path(@club)
    assert_select "[data-filters] select[name=section] option", count: 3
    assert_select "[aria-label='Filters in use']", count: 0

    get club_answers_path(@club, section: "photo_wall")
    assert_select "[data-answers-issue]", count: 1
    assert_no_match "Bob's first page", response.body
    assert_select "[data-answers-issue] img", minimum: 1

    get club_answers_path(@club, section: "photo_wall", member_id: @alice_member.id)
    assert_match "Nothing here with these filters.", response.body
    assert_select "[aria-label='Filters in use'] a[href=?]", club_answers_path(@club, section: "photo_wall"), text: /Alice/
    assert_select "[aria-label='Filters in use'] a[href=?]", club_answers_path(@club, member_id: @alice_member.id), text: /Photo Wall/
    assert_select "[aria-label='Filters in use'] a[href=?]", club_answers_path(@club), text: "Clear all"

    get club_answers_path(@club, section: "nonsense")
    assert_select "[data-answers-issue]", count: 2
  end

  test "answers from an open issue stay out of the archive" do
    create_answer(@bob_member, question_for(@open), content: "Not out yet")
    sign_in_as @alice
    get club_answers_path(@club)
    assert_no_match "Not out yet", response.body
  end

  test "a hidden member can't be picked in the archive" do
    HiddenMember.create!(hider: @alice_member, hidden: @bob_member)
    sign_in_as @alice
    get club_answers_path(@club, member_id: @bob_member.id)
    assert_no_match "Bob's first page", response.body
  end

  test "outsiders can't see photos or answers" do
    sign_in_as users(:carol)
    get club_photos_path(@club)
    assert_redirected_to root_path
    get club_answers_path(@club)
    assert_redirected_to root_path
  end

  private

  def photo_answer(member, issue)
    question = issue.issue_questions.find_by!(section: "photo_wall")
    answer = Answer.create!(member: member, issue_question: question, content: "")
    answer.images.attach(io: StringIO.new(PNG_BYTES), filename: "photo.png", content_type: "image/png")
    answer
  end
end
