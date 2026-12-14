require "test_helper"

class UpNextFlowTest < ActionDispatch::IntegrationTest
  PNG_BYTES = "\x89PNG\r\n\x1A\n".b + ("\0" * 32)

  setup do
    @club = create_club(owner: users(:alice), title: "Book Club")
    @member = add_member(@club, users(:bob))
    @issue = current_issue_for(@club)
    @cards = UpNext.new(users(:bob)).cards.map(&:question)
    @first = @cards.first
    sign_in_as users(:bob)
  end

  def save_params(question, content: "A fine answer", skip: [])
    { question_id: question.id, answers: { question.id => { content: content } }, skip: skip }
  end

  test "home shows one card for the first question waiting" do
    get clubs_path
    assert_response :success
    assert_select "turbo-frame#up_next #up-next", count: 1
    assert_select "#up-next", text: /Book Club/
    assert_select "#up-next", text: /#{Regexp.escape(@issue.title)}/
    assert_select "#up-next", text: /#{Regexp.escape(@first.prompt)}/
    assert_select "#up-next form[action=?][method=post]", up_next_path do
      assert_select "textarea[name=?]", "answers[#{@first.id}][content]"
      assert_select "input[type=hidden][name=question_id][value=?]", @first.id.to_s
      assert_select "button", "Save and next"
    end
    assert_select "#up-next form[action=?][method=get]", clubs_path do
      assert_select "input[type=hidden][name='skip[]'][value=?]", @first.id.to_s
    end
    assert_select "#up-next button", "Skip for now"
    assert_select "#up-next a[href=?][data-turbo-frame=_top]", club_issues_path(@club), text: "Book Club"
    assert_select "#up-next a[href=?][data-turbo-frame=_top][title=?]", club_issue_path(@club, @issue), "See the whole issue", text: @issue.title
  end

  test "the question is the heading, Save and next comes last, and progress counts this issue" do
    get clubs_path
    assert_select "#up-next h2", @first.prompt
    assert_select "#up-next [data-up-next-target=actions] button:last-child", "Save and next"
    total = UpNext.new(users(:bob)).position_in(UpNext.new(users(:bob)).current).last
    assert_select "#up-next [aria-label=?]", "Question 1 of #{total}", text: "1 of #{total}"
    assert_select "#up-next", text: /Goes out /
  end

  test "the card says how many in the club have answered, never who" do
    get clubs_path
    assert_select "#up-next [data-answered-count]", text: /Nobody in Book Club has answered yet\. Be the first\./
    create_answer(@club.membership(users(:alice)), @first, content: "Mine")
    get clubs_path
    assert_select "#up-next [data-answered-count]", text: /1 of 2 in Book Club has answered\./
  end

  test "the card autosaves to the same drafts as the answer form" do
    get clubs_path
    assert_select "#up-next form[data-controller~='answer-draft'][data-answer-draft-url-value=?]", club_issue_reply_draft_path(@club, @issue)
  end

  test "a draft from the answer form opens on the card, marked" do
    AnswerDraft.create!(member: @member, issue_question: @first, content: "Half a thought")
    get clubs_path
    assert_select "#up-next textarea", text: "Half a thought"
    assert_select "#up-next details[data-draft-mark]:not([hidden])"
  end

  test "save and next saves that one answer, clears its draft and shows the next card" do
    AnswerDraft.create!(member: @member, issue_question: @first, content: "draft")
    post up_next_path, params: save_params(@first)
    assert_redirected_to clubs_path
    assert_equal "A fine answer", Answer.find_by!(member: @member, issue_question: @first).content
    assert_not AnswerDraft.exists?(member: @member, issue_question: @first)

    follow_redirect!
    assert_select "#up-next", text: /#{Regexp.escape(@cards.second.prompt)}/
    assert_select "#up-next", text: /✓ Saved/
    assert_select "#up-next[data-up-next-focus-value=true]"
  end

  test "with Turbo, save swaps in the next card and refreshes the clubs list" do
    post up_next_path, params: save_params(@first), as: :turbo_stream
    assert_response :success
    assert_equal "text/vnd.turbo-stream.html", response.media_type
    assert_select "turbo-stream[action=replace][target=up_next]" do
      assert_select "template", text: /#{Regexp.escape(@cards.second.prompt)}/
      assert_select "template", text: /✓ Saved/
    end
    assert_select "turbo-stream[action=replace][target=clubs-list]"
  end

  test "save keeps this visit's skips" do
    post up_next_path, params: save_params(@cards.second, skip: [ @first.id ])
    assert_redirected_to clubs_path(skip: [ @first.id ])
    follow_redirect!
    assert_select "#up-next", text: /#{Regexp.escape(@cards.third.prompt)}/
  end

  test "an empty answer isn't saved and says so" do
    post up_next_path, params: save_params(@first, content: "  ")
    assert_response :unprocessable_entity
    assert_select "#up-next [role=alert]", text: /Write an answer/
    assert_not Answer.answered.exists?(member: @member, issue_question: @first)
  end

  test "a photo picked on the card saves with it" do
    photo = @issue.issue_questions.find_by!(section: "photo_wall")
    post club_issue_reply_photos_path(@club, @issue), params: { question_id: photo.id, photo: png }
    assert_response :created

    post up_next_path, params: { question_id: photo.id, answers: { photo.id => { images: [ "" ] } } }
    assert_redirected_to clubs_path
    assert Answer.find_by!(member: @member, issue_question: photo).images.attached?
  end

  test "a text card takes the focus after a skip, and not on a plain visit" do
    text = @cards.drop(1).find { |q| q.kind == "text" }
    get clubs_path(skip: @cards.take_while { |q| q != text }.map(&:id))
    assert_select "#up-next textarea[autofocus][name=?]", "answers[#{text.id}][content]"
    get clubs_path
    assert_select "#up-next textarea[autofocus]", count: 0
  end

  test "a photo question shows the photo tiles" do
    photo = @issue.issue_questions.find_by!(section: "photo_wall")
    skip = @cards.take_while { |q| q != photo }.map(&:id)
    get clubs_path(skip: skip)
    assert_select "#up-next [data-controller=photo-upload][data-photo-upload-upload-url-value=?]", club_issue_reply_photos_path(@club, @issue)
  end

  test "skip for now moves to the next card, for this visit only" do
    get clubs_path(skip: [ @first.id ])
    assert_select "#up-next", text: /#{Regexp.escape(@cards.second.prompt)}/
    assert_select "#up-next form[method=get] input[name='skip[]']", count: 2
    assert_select "#up-next[data-up-next-focus-value=true]"

    get clubs_path
    assert_select "#up-next", text: /#{Regexp.escape(@first.prompt)}/
  end

  test "after skipping everything, the skipped cards are a tap away" do
    get clubs_path(skip: @cards.map(&:id))
    assert_select "#up-next", text: /skipped the rest/
    assert_select "#up-next a[href=?]", clubs_path, text: "Go through them again"
  end

  test "all caught up says when the next issue goes out" do
    @cards.each { |question| create_answer(@member, question) }
    get clubs_path
    assert_select "#up-next", text: /You're all caught up ✨/
    assert_select "#up-next", text: /#{Regexp.escape(@issue.title)} goes out/
    assert_select "#up-next form", count: 0
  end

  test "announcements are only for club admins" do
    announcement = @issue.issue_questions.find_by!(section: "announcements")
    assert_not_includes @cards, announcement
    assert_no_difference -> { Answer.count } do
      post up_next_path, params: save_params(announcement)
    end
    assert_redirected_to root_path
  end

  test "a sent issue takes no answers" do
    @issue.update_column(:sent_at, Time.current)
    assert_no_difference -> { Answer.count } do
      post up_next_path, params: save_params(@first)
    end
    assert_redirected_to root_path
  end

  test "an outsider can't answer in a club" do
    sign_in_as users(:carol)
    assert_no_difference -> { Answer.count } do
      post up_next_path, params: save_params(@first)
    end
    assert_redirected_to root_path
  end

  test "a pending invite can't answer" do
    pending = create_club(owner: users(:alice), title: "Pending")
    add_member(pending, users(:carol), active: false)
    question = question_for(current_issue_for(pending))
    sign_in_as users(:carol)
    assert_no_difference -> { Answer.count } do
      post up_next_path, params: save_params(question)
    end
    assert_redirected_to root_path
  end

  test "a paused club takes no answers" do
    question = @first
    @club.update!(active: false)
    assert_no_difference -> { Answer.count } do
      post up_next_path, params: save_params(question)
    end
  end

  test "the answers in a save must be for the card's question" do
    post up_next_path, params: { question_id: @first.id, answers: { @cards.second.id => { content: "sneaky" } } }
    assert_not Answer.exists?(member: @member, issue_question: @cards.second)
  end

  test "a signed-out save goes to sign in" do
    delete session_path(Session.last)
    post up_next_path, params: save_params(@first)
    assert_redirected_to sign_in_path
  end

  private

  def png
    Rack::Test::UploadedFile.new(StringIO.new(PNG_BYTES), "image/png", original_filename: "photo.png")
  end
end
