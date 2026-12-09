require "test_helper"

# The question bank is global, so only a platform admin may change it, from /admin.
class QuestionsTest < ActionDispatch::IntegrationTest
  admin_emails "admin@example.com"

  setup do
    @alice = users(:alice)
    @club = create_club(owner: @alice)
    @question = questions(:highlight)
  end

  test "club owner can't change or remove bank questions" do
    sign_in_as @alice
    patch "/admin/questions/#{@question.id}", params: { question: { asked_by: "Hacker" } }
    assert_redirected_to "/"
    assert_no_difference "Question.count" do
      delete "/admin/questions/#{@question.id}"
    end
    assert_redirected_to "/"
    assert_not_equal "Hacker", @question.reload.asked_by
  end

  test "club owner can't add bank questions" do
    sign_in_as @alice
    assert_no_difference "Question.count" do
      post "/admin/questions", params: { question: { prompt: "Hacked?", asked_by: "Hacker" } }
    end
    assert_redirected_to "/"
  end

  test "old club question links send people to the admin bank" do
    sign_in_as @alice
    get club_question_path(@club, @question)
    assert_redirected_to "/admin/questions"
  end

  test "signed out visitor is sent to sign in" do
    delete "/admin/questions/#{@question.id}"
    assert_redirected_to "/sign_in"
    assert Question.exists?(@question.id)
  end

  test "platform admin can remove a bank question" do
    sign_in_as create_admin
    assert_difference "Question.count", -1 do
      delete "/admin/questions/#{@question.id}"
    end
  end
end
