require "test_helper"

class IssuesAndAnswersTest < ActionDispatch::IntegrationTest
  setup do
    @alice = users(:alice)
    @bob = users(:bob)
    @club = create_club(owner: @alice, title: "Alice's Club")
    @alice_member = @club.membership(@alice)
    @bob_member = add_member(@club, @bob)
    @issue = current_issue_for(@club)
    @question = question_for(@issue)
  end

  test "issues index" do
    sign_in_as @bob
    get club_issues_path(@club)
    assert_response :success
    assert_select "##{ActionView::RecordIdentifier.dom_id(@issue)}" do
      assert_select "h2", @issue.title
      assert_select "a[href=?]", club_issue_new_reply_path(@club, @issue), text: "Reply Now"
    end
    assert_select "nav a[href=?]", club_members_path(@club)
  end

  test "issues index is not allowed for an outsider" do
    sign_in_as users(:carol)
    get club_issues_path(@club)
    assert_redirected_to root_path
  end

  test "issue show lists answers" do
    create_answer(@bob_member, @question, content: "Bob's big week")
    sign_in_as @alice
    get club_issue_path(@club, @issue)
    assert_response :success
    assert_select "h1", "Alice's Club"
    assert_select "h3", @question.prompt
    assert_select "div", /Bob's big week/
    assert_select "button", /Comments \(0\)/
  end

  test "issue edit for owner" do
    sign_in_as @alice
    get edit_club_issue_path(@club, @issue)
    assert_response :success
    assert_select "#issue-questions"
    assert_select "form[action=?]", club_issue_path(@club, @issue)
  end

  test "issue update" do
    sign_in_as @alice
    new_deliver_at = @issue.deliver_at + 1.day
    patch club_issue_path(@club, @issue), params: { issue: { deliver_at: new_deliver_at } }
    assert_redirected_to edit_club_issue_path(@club, @issue)
    assert_in_delta new_deliver_at.to_i, @issue.reload.deliver_at.to_i, 60
  end

  test "new reply form" do
    sign_in_as @bob
    get club_issue_new_reply_path(@club, @issue)
    assert_response :success
    assert_select "h1", "Replying as Bob Member"
    assert_select "form[action=?]", club_issue_answers_path(@club, @issue) do
      assert_select "textarea[name=?]", "answers[#{@question.id}][content]"
    end
  end

  test "edit reply form" do
    create_answer(@bob_member, @question, content: "First draft")
    sign_in_as @bob
    get club_issue_edit_reply_path(@club, @issue)
    assert_response :success
    assert_select "textarea[name=?]", "answers[#{@question.id}][content]", text: /First draft/
  end

  test "post reply creates answers" do
    sign_in_as @bob
    assert_difference "Answer.count", 1 do
      post club_issue_reply_path(@club, @issue), params: { answers: { @question.id => { content: "Great week" } } }
    end
    assert_redirected_to club_issues_url(@club)
    assert_equal "Great week", Answer.find_by(member: @bob_member, issue_question: @question).content
  end

  test "post reply updates an existing answer" do
    answer = create_answer(@bob_member, @question, content: "v1")
    sign_in_as @bob
    assert_no_difference "Answer.count" do
      post club_issue_answers_path(@club, @issue), params: { answers: { @question.id => { content: "v2" } } }
    end
    assert_equal "v2", answer.reload.content
  end

  test "post reply to an existing answer after delivery is rejected" do
    create_answer(@bob_member, @question, content: "v1")
    @issue.update_column(:sent_at, Time.current)
    sign_in_as @bob
    post club_issue_reply_path(@club, @issue), params: { answers: { @question.id => { content: "late" } } }
    assert_response :unprocessable_entity
    assert_match "Cannot update answer after issue has been delivered", response.body
  end

  test "answer show page" do
    answer = create_answer(@bob_member, @question)
    sign_in_as @alice
    get club_issue_answer_path(@club, @issue, answer)
    assert_response :success
    assert_select "p", @question.prompt
    assert_select "form[action=?]", club_issue_answer_comments_path(@club, @issue, answer)
  end

  test "post comment notifies the answer author" do
    answer = create_answer(@bob_member, @question)
    sign_in_as @alice
    assert_difference "Comment.count", 1 do
      assert_enqueued_emails 1 do
        post club_issue_answer_comments_path(@club, @issue, answer), params: { comment: { content: "Love it" } }
      end
    end
    assert_redirected_to club_issue_answer_path(@club, @issue, answer)
    assert_equal @alice_member, Comment.last.member
  end

  test "post comment via turbo stream" do
    answer = create_answer(@bob_member, @question)
    sign_in_as @alice
    post club_issue_answer_comments_path(@club, @issue, answer), params: { comment: { content: "Streamed" } }, as: :turbo_stream
    assert_response :success
    assert_select "turbo-stream[action=prepend][target=?]", "comments-#{answer.id}"
  end

  test "own comment does not send a notification" do
    answer = create_answer(@bob_member, @question)
    sign_in_as @bob
    assert_no_enqueued_emails do
      post club_issue_answer_comments_path(@club, @issue, answer), params: { comment: { content: "Me again" } }
    end
  end

  test "deliver issue sends emails to active members" do
    sign_in_as @alice
    assert_enqueued_emails 2 do
      post club_issue_deliver_path(@club, @issue)
    end
    assert_redirected_to club_issue_path(@club, @issue)
    assert @issue.reload.sent?
  end
end
