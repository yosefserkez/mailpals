require "test_helper"

class AnswerSubmissionTest < ActiveSupport::TestCase
  setup do
    @club = create_club(owner: users(:alice))
    @bob = add_member(@club, users(:bob))
    @issue = current_issue_for(@club)
    @question = question_for(@issue)
  end

  def submit(answers, member: @bob, issue: @issue, photo_ids_to_delete: [])
    params = ActionController::Parameters.new(answers: answers, photo_ids_to_delete: photo_ids_to_delete)
    AnswerSubmission.from_params(params, member: member, issue: issue).save!
  end

  test "saves an answer per question for the member" do
    submit({ @question.id.to_s => { content: "Great week" } })
    assert_equal "Great week", @question.answers.find_by(member: @bob).content
  end

  test "updates an existing answer instead of adding one" do
    create_answer(@bob, @question, content: "v1")
    assert_no_difference -> { Answer.count } do
      submit({ @question.id.to_s => { content: "v2" } })
    end
    assert_equal "v2", @question.answers.find_by(member: @bob).content
  end

  test "a crafted issue_question_id in the body can't move the answer to another issue" do
    other_question = question_for(current_issue_for(create_club(owner: users(:carol))))

    submit({ @question.id.to_s => { content: "Mine", issue_question_id: other_question.id } })

    assert_equal "Mine", @question.answers.find_by(member: @bob).content
    assert_empty other_question.answers
  end

  test "a question from another issue in the key is rejected" do
    other_question = question_for(current_issue_for(create_club(owner: users(:carol))))
    assert_raises(ActiveRecord::RecordNotFound) do
      submit({ other_question.id.to_s => { content: "Nope" } })
    end
    assert_empty other_question.answers
  end
end
