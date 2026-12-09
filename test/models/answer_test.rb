require "test_helper"

class AnswerTest < ActiveSupport::TestCase
  setup do
    @club = create_club(owner: users(:alice))
    @member = @club.membership(users(:alice))
    @issue = current_issue_for(@club)
    @question = question_for(@issue)
  end

  test "one answer per member per question" do
    create_answer(@member, @question)
    duplicate = Answer.new(member: @member, issue_question: @question, content: "again")
    assert_not duplicate.valid?
    assert duplicate.errors.of_kind?(:member_id, :taken)
  end

  test "can't update after the issue is delivered" do
    answer = create_answer(@member, @question)
    @issue.update_column(:sent_at, Time.current)
    assert_not answer.reload.update(content: "late")
    assert_includes answer.errors[:base], "Cannot update answer after issue has been delivered"
  end

  test "unanswered? when blank without images" do
    assert Answer.new(member: @member, issue_question: @question).unanswered?
    assert_not create_answer(@member, @question).unanswered?
  end

  test "image answers attach files" do
    photo_question = @issue.issue_questions.find_by!(section: "photo_wall")
    answer = create_answer(@member, photo_question, content: "")
    answer.images.attach(io: StringIO.new("fake-png"), filename: "photo.png", content_type: "image/png")
    assert answer.images.attached?
    assert_not answer.unanswered?
  end
end
