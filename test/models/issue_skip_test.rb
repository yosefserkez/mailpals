require "test_helper"

# "Not this time" for one issue: IssueSkip, and everything that stops asking.
class IssueSkipTest < ActiveSupport::TestCase
  PNG_BYTES = "\x89PNG\r\n\x1A\n".b + ("\0" * 32)

  setup do
    @bob = users(:bob)
    @club = create_club(owner: users(:alice), title: "Book Club")
    @member = add_member(@club, @bob)
    @issue = current_issue_for(@club)
    @question = question_for(@issue)
  end

  test "sitting out is per member and per issue, and doing it twice keeps one row" do
    2.times { IssueSkip.sit_out!(@member, @issue) }

    assert_equal 1, IssueSkip.count
    assert @issue.sat_out_by?(@member)
    assert_not @issue.sat_out_by?(@club.membership(users(:alice)))
    assert_not @issue.waiting_for_reply?(@member)
  end

  test "someone who already answered has nothing to sit out" do
    create_answer(@member, @question)
    IssueSkip.sit_out!(@member, @issue)
    assert_not @issue.sat_out_by?(@member)
  end

  test "a real answer ends it, a blank row doesn't" do
    IssueSkip.sit_out!(@member, @issue)
    answer = create_answer(@member, @question, content: " \n")
    assert @issue.sat_out_by?(@member)

    answer.update!(content: "Fine, one line.")
    assert_not @issue.sat_out_by?(@member)
  end

  test "a photo with no words ends it too, straight from the draft" do
    photo_question = @issue.issue_questions.find_by!(section: "photo_wall")
    draft = AnswerDraft.create!(member: @member, issue_question: photo_question, content: "")
    draft.images.attach(io: StringIO.new(PNG_BYTES), filename: "a.png", content_type: "image/png")
    IssueSkip.sit_out!(@member, @issue)

    AnswerSubmission.new(member: @member, issue: @issue, answers_params: { photo_question.id.to_s => { images: [ "" ] } }).save!
    assert_not @issue.sat_out_by?(@member)
  end

  test "an answer ends only that member's, on that issue" do
    alice = @club.membership(users(:alice))
    other = @club.issues.create!(title: "Another", open_at: 1.day.ago, deliver_at: 9.days.from_now)
    IssueSkip.sit_out!(@member, @issue)
    IssueSkip.sit_out!(@member, other)
    IssueSkip.sit_out!(alice, @issue)
    create_answer(@member, @question)

    assert other.sat_out_by?(@member)
    assert @issue.sat_out_by?(alice)
  end

  test "the badge count and Up next leave it out" do
    IssueSkip.sit_out!(@member, @issue)
    assert_not_includes @bob.issues_awaiting_answer, @issue
    assert UpNext.new(@bob).caught_up?
    assert_includes users(:alice).issues_awaiting_answer, @issue
  end

  test "the clubs list says so instead of answered" do
    IssueSkip.sit_out!(@member, @issue)
    line = ClubsList.new(@bob, UpNext.new(@bob)).lines.sole
    assert line.open
    assert line.sat_out
  end

  test "they still get the newsletter" do
    IssueSkip.sit_out!(@member, @issue)
    assert_enqueued_emails(2) { @issue.send_delivery_emails }
  end

  test "skips go with their issue and their member" do
    IssueSkip.sit_out!(@member, @issue)
    IssueSkip.sit_out!(@club.membership(users(:alice)), @issue)
    @member.destroy!
    assert_equal 1, IssueSkip.count
    @issue.destroy!
    assert_equal 0, IssueSkip.count
  end
end
