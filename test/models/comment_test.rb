require "test_helper"

class CommentTest < ActiveSupport::TestCase
  test "requires content" do
    club = create_club(owner: users(:alice))
    member = club.membership(users(:alice))
    answer = create_answer(member, question_for(current_issue_for(club)))

    assert_not Comment.new(member: member, answer: answer, content: "").valid?
    assert create_comment(member, answer).persisted?
    assert_equal 1, answer.comments.count
  end
end
