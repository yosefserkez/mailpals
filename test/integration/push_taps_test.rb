require "test_helper"

class PushTapsTest < ActionDispatch::IntegrationTest
  setup do
    @club = create_club(owner: users(:alice), title: "Book Club")
    @bob = add_member(@club, users(:bob))
    @issue = current_issue_for(@club)
    @question = question_for(@issue)
    sign_in_as users(:bob)
  end

  test "a reminder tap counts once, drops the param, and counts the answer it leads to" do
    get club_issue_new_reply_path(@club, @issue, push: "reminder")
    assert_redirected_to club_issue_new_reply_path(@club, @issue)
    follow_redirect!
    assert_response :success

    post club_issue_answers_path(@club, @issue), params: { answers: { @question.id => { content: "From my phone" } } }
    post club_issue_answers_path(@club, @issue), params: { answers: { @question.id => { content: "Edited" } } }

    assert_equal 1, AnalyticsEvent.where(name: "push_reminder_opened", user_id: users(:bob).id, issue_id: @issue.id).count
    assert_equal 1, AnalyticsEvent.where(name: "push_answer_saved", member_id: @bob.id, issue_id: @issue.id).count
  end

  test "an answer with no reminder tap is not counted as a push answer" do
    post club_issue_answers_path(@club, @issue), params: { answers: { @question.id => { content: "From email" } } }
    assert_equal 0, AnalyticsEvent.where(name: "push_answer_saved").count
  end

  test "a comment tap keeps its other params" do
    get club_issue_path(@club, @issue, push: "comment", answer: 1, comment: 2)
    assert_redirected_to club_issue_path(@club, @issue, answer: 1, comment: 2)
    assert_equal 1, AnalyticsEvent.where(name: "push_comment_opened").count
  end

  test "an unknown kind or another club's issue records nothing but still cleans the URL" do
    get club_issue_path(@club, @issue, push: "bogus")
    assert_redirected_to club_issue_path(@club, @issue)

    other = create_club(owner: users(:carol), title: "Other")
    get club_issue_path(@club, current_issue_for(other), push: "issue")
    assert_equal 0, AnalyticsEvent.count
  end
end
