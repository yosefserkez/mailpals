require "test_helper"

class IssueQuestionsTest < ActionDispatch::IntegrationTest
  setup do
    @alice = users(:alice)
    @bob = users(:bob)
    @carol = users(:carol)
    @club = create_club(owner: @alice, title: "Alice's Club")
    add_member(@club, @bob)
    @issue = current_issue_for(@club)
    @question = question_for(@issue)
  end

  test "owner adds a question" do
    sign_in_as @alice
    assert_difference "@issue.issue_questions.count", 1 do
      post club_issue_issue_questions_path(@club, @issue), params: { issue_question: { prompt: "Best book?", asked_by: "Alice" } }, as: :turbo_stream
    end
    assert_response :success
  end

  test "owner updates and removes a question" do
    sign_in_as @alice
    patch club_issue_issue_question_path(@club, @issue, @question), params: { issue_question: { prompt: "Edited" } }
    assert_redirected_to club_issue_issue_questions_path(@club, @issue)
    assert_equal "Edited", @question.reload.prompt

    delete club_issue_issue_question_path(@club, @issue, @question), as: :turbo_stream
    assert_response :success
    assert_not IssueQuestion.exists?(@question.id)
  end

  test "outsider can't add, change or remove questions" do
    sign_in_as @carol
    assert_no_difference "IssueQuestion.count" do
      post club_issue_issue_questions_path(@club, @issue), params: { issue_question: { prompt: "Click this link", asked_by: "Admin" } }
    end
    assert_redirected_to root_path

    patch club_issue_issue_question_path(@club, @issue, @question), params: { issue_question: { prompt: "Phish" } }
    assert_redirected_to root_path
    delete club_issue_issue_question_path(@club, @issue, @question)
    assert_redirected_to root_path
    assert_not_equal "Phish", @question.reload.prompt
  end

  test "outsider can't read questions" do
    sign_in_as @carol
    get club_issue_issue_question_path(@club, @issue, @issue)
    assert_redirected_to root_path
  end

  test "plain member can't add questions" do
    sign_in_as @bob
    assert_no_difference "IssueQuestion.count" do
      post club_issue_issue_questions_path(@club, @issue), params: { issue_question: { prompt: "Mine", asked_by: "Bob" } }
    end
    assert_redirected_to root_path
  end

  test "owner of another club can't reach this club's issue through their own club" do
    carol_club = create_club(owner: @carol, title: "Carol's Club")
    sign_in_as @carol
    assert_no_difference "IssueQuestion.count" do
      post club_issue_issue_questions_path(carol_club, @issue), params: { issue_question: { prompt: "Phish", asked_by: "Carol" } }
    end
    assert_response :not_found
  end
end
