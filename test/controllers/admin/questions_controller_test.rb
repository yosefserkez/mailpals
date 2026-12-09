require "test_helper"

class Admin::QuestionsControllerTest < ActionDispatch::IntegrationTest
  admin_emails "admin@example.com"

  setup do
    @admin = create_admin
  end

  test "filters questions by category" do
    Question.create!(prompt: "Favorite book?", category: "books")
    Question.create!(prompt: "Favorite food?", category: "food")
    sign_in_as @admin

    get admin_questions_path(category: "books")
    assert_response :success
    assert_select "td", text: "Favorite book?"
    assert_select "td", text: "Favorite food?", count: 0
  end

  test "creates a question and writes an audit row" do
    sign_in_as @admin

    assert_difference -> { Question.count } => 1, -> { AdminAction.where(action: "question.create").count } => 1 do
      post admin_questions_path, params: { question: { prompt: "Best trip?", category: "travel" } }
    end
    assert_redirected_to admin_questions_path
    assert_equal "travel", Question.last.category
  end

  test "create without a category shows errors" do
    sign_in_as @admin

    assert_no_difference -> { Question.count } do
      post admin_questions_path, params: { question: { prompt: "Best trip?", category: "" } }
    end
    assert_response :unprocessable_entity
    assert_match "Category can&#39;t be blank", response.body
  end

  test "updates and deletes a question with audit rows" do
    question = Question.create!(prompt: "Old?", category: "misc")
    sign_in_as @admin

    patch admin_question_path(question), params: { question: { prompt: "New?" } }
    assert_redirected_to admin_questions_path
    assert_equal "New?", question.reload.prompt

    delete admin_question_path(question)
    assert_redirected_to admin_questions_path
    assert_not Question.exists?(question.id)
    assert_equal %w[question.delete question.update], AdminAction.order(:id).pluck(:action).sort
  end

  test "non-admin cannot change the question bank" do
    sign_in_as create_user

    post admin_questions_path, params: { question: { prompt: "Sneaky?", category: "x" } }
    assert_redirected_to root_path
    assert_not Question.exists?(prompt: "Sneaky?")
  end
end
