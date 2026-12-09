require "test_helper"

# The question bank is global, so only the platform admin may change it.
class QuestionsTest < ActionDispatch::IntegrationTest
  setup do
    @alice = users(:alice)
    @club = create_club(owner: @alice)
    @question = questions(:highlight)
  end

  test "club owner can't change or remove bank questions" do
    sign_in_as @alice
    patch club_question_path(@club, @question), params: { question: { asked_by: "Hacker" } }
    assert_redirected_to "/sign_in"
    assert_no_difference "Question.count" do
      delete club_question_path(@club, @question)
    end
    assert_redirected_to "/sign_in"
    assert_not_equal "Hacker", @question.reload.asked_by
  end

  test "club owner can't read or add bank questions" do
    sign_in_as @alice
    get club_question_path(@club, @question)
    assert_redirected_to "/sign_in"
    assert_no_difference "Question.count" do
      post club_questions_path(@club), params: { question: { asked_by: "Hacker" } }
    end
    assert_redirected_to "/sign_in"
  end

  test "signed out visitor is sent to sign in" do
    delete club_question_path(@club, @question)
    assert_redirected_to "/sign_in"
    assert Question.exists?(@question.id)
  end

  # The HTML views are broken (see known_bugs_test.rb), so use the JSON format here.
  test "platform admin can remove a bank question" do
    sign_in_as create_user(email: "yosefserkez@gmail.com")
    assert_difference "Question.count", -1 do
      delete club_question_path(@club, @question), as: :json
    end
    assert_response :no_content
  end
end
