require "test_helper"

class MemberDeletionTest < ActiveSupport::TestCase
  setup do
    @owner = create_user
    @club = create_club(owner: @owner)
    @user = create_user
    @member = add_member(@club, user: @user)
    @other = @club.members.find_by(user: @owner)

    question = @club.issues.first.issue_questions.create!(section: Club.sections.first, title: "Q", prompt: "How are you?", kind: "text")
    @answer = Answer.create!(member: @member, issue_question: question, content: "Fine")
    other_answer = Answer.create!(member: @other, issue_question: question, content: "Good")
    Comment.create!(member: @other, answer: @answer, content: "Nice")
    Comment.create!(member: @member, answer: other_answer, content: "Same")
    HiddenMember.create!(hider: @member, hidden: @other)
    HiddenMember.create!(hider: @other, hidden: @member)
  end

  test "destroying a user removes their memberships, answers, comments and hide rows" do
    assert_nothing_raised { @user.destroy! }
    assert_not Member.exists?(@member.id)
    assert_not Answer.exists?(@answer.id)
    assert_equal 0, Comment.where(member_id: @member.id).count
    assert_equal 0, HiddenMember.where(hidden_id: @member.id).or(HiddenMember.where(hider_id: @member.id)).count
  end

  test "user answers resolve through memberships" do
    assert_equal [ @answer ], @user.answers.to_a
  end

  test "destroying a club with member content succeeds" do
    assert_nothing_raised { @club.destroy! }
    assert_not Club.exists?(@club.id)
  end

  test "destroying a user removes their broadcast rows and keeps broadcasts they created" do
    broadcast = Broadcast.create!(subject: "Hi", body: "Body", created_by: @user)
    broadcast.recipients.create!(user: @user)
    SentEmail.create!(mailer: "BroadcastMailer", to: @user.email, user: @user, broadcast_id: broadcast.id)

    @user.destroy!
    assert_equal 0, BroadcastRecipient.where(user_id: @user.id).count
    assert_nil broadcast.reload.created_by_id
    assert_equal 1, SentEmail.where(broadcast_id: broadcast.id, user_id: nil).count
  end
end
