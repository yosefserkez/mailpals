require "test_helper"

class AnswerDraftsTest < ActionDispatch::IntegrationTest
  setup do
    @club = create_club(owner: users(:alice))
    @bob = add_member(@club, users(:bob))
    @issue = current_issue_for(@club)
    @question = question_for(@issue)
  end

  test "typing autosaves a draft and the form opens on it, marked" do
    create_answer(@bob, @question, content: "Saved words")
    sign_in_as users(:bob)

    patch club_issue_reply_draft_path(@club, @issue), params: { answers: { @question.id => { content: "Draft words" } } }
    assert_response :success
    assert_equal [ @question.id ], response.parsed_body["drafts"]

    get club_issue_edit_reply_path(@club, @issue)
    assert_select "textarea", text: "Draft words"
    assert_select "[data-draft-question='#{@question.id}'] [data-draft-mark]:not([hidden])", text: /Draft/
    assert_select "[data-draft-question='#{@question.id}'] [data-draft-mark] [data-saved-version]", text: "Saved words"
    assert_select "#answer-draft-notice:not([hidden])", text: "Discard all drafts"
  end

  test "an answer with no draft isn't marked" do
    create_answer(@bob, @question, content: "Saved words")
    sign_in_as users(:bob)
    get club_issue_edit_reply_path(@club, @issue)
    assert_select "textarea", text: "Saved words"
    assert_select "[data-draft-question='#{@question.id}'] [data-draft-mark]:not([hidden])", count: 0
    assert_select "#answer-draft-notice[hidden]"
  end

  test "a draft never reaches the issue page" do
    create_answer(@bob, @question, content: "Saved words")
    AnswerDraft.create!(member: @bob, issue_question: @question, content: "Secret draft")
    sign_in_as users(:alice)
    get club_issue_path(@club, @issue)
    assert_no_match "Secret draft", response.body
  end

  test "discarding one draft leaves the others" do
    other = @issue.issue_questions.where.not(id: @question.id).first
    AnswerDraft.create!(member: @bob, issue_question: @question, content: "One")
    AnswerDraft.create!(member: @bob, issue_question: other, content: "Two")
    sign_in_as users(:bob)

    delete club_issue_reply_draft_path(@club, @issue), params: { question_id: @question.id }
    assert_equal [ other.id ], response.parsed_body["drafts"]

    delete club_issue_reply_draft_path(@club, @issue)
    assert_empty AnswerDraft.for(@bob, @issue)
  end

  test "saving turns the draft into the answer" do
    AnswerDraft.create!(member: @bob, issue_question: @question, content: "Draft words")
    sign_in_as users(:bob)
    post club_issue_reply_path(@club, @issue), params: { answers: { @question.id => { content: "Draft words" } } }
    assert_redirected_to club_issues_url(@club)
    assert_equal "Draft words", @question.answers.find_by(member: @bob).content
    assert_empty AnswerDraft.for(@bob, @issue)
  end

  test "the form always sends the photo question, so its draft photos save" do
    photo_question = @issue.issue_questions.find_by!(section: "photo_wall")
    sign_in_as users(:bob)
    get club_issue_new_reply_path(@club, @issue)
    assert_select "input[type=hidden][name=?][value='']", "answers[#{photo_question.id}][images][]"
  end

  test "the answer link keeps drafts with no sign-in" do
    patch answer_link_draft_path(token: AnswerLink.token_for(@bob, @issue)), params: { answers: { @question.id => { content: "From email" } } }
    assert_response :success
    assert_equal "From email", AnswerDraft.find_by!(member: @bob, issue_question: @question).content
  end

  test "an issue that went out takes no drafts" do
    @issue.update_column(:sent_at, Time.current)
    sign_in_as users(:bob)
    patch club_issue_reply_draft_path(@club, @issue), params: { answers: { @question.id => { content: "Late" } } }
    assert_response :unprocessable_entity
    assert_empty AnswerDraft.for(@bob, @issue)
  end

  test "an outsider can't write drafts" do
    sign_in_as users(:carol)
    patch club_issue_reply_draft_path(@club, @issue), params: { answers: { @question.id => { content: "Hi" } } }
    assert_empty AnswerDraft.where(issue_question: @question)
  end
end
