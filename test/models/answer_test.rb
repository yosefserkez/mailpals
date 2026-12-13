require "test_helper"

class AnswerTest < ActiveSupport::TestCase
  # PNG magic bytes, so Active Storage identifies the upload as image/png.
  PNG_BYTES = "\x89PNG\r\n\x1A\n".b + ("\0" * 32)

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

  test "can't add an answer after the issue is delivered" do
    @issue.update_column(:sent_at, Time.current)
    answer = Answer.new(member: @member, issue_question: @question.reload, content: "late")
    assert_not answer.valid?
    assert_includes answer.errors[:base], "This issue already went out, so you can't change your answer."
  end

  test "can't update after the issue is delivered" do
    answer = create_answer(@member, @question)
    @issue.update_column(:sent_at, Time.current)
    assert_not answer.reload.update(content: "late")
    assert_includes answer.errors[:base], "This issue already went out, so you can't change your answer."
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

  test "image uploads must be images" do
    answer = photo_answer
    assert_not answer.images.attach(io: StringIO.new("plain text"), filename: "notes.txt", content_type: "text/plain")
    assert_includes answer.errors[:images], "must be JPEG, PNG, WebP, GIF or HEIC files"
  end

  test "image uploads have a size cap" do
    answer = photo_answer
    big = StringIO.new(PNG_BYTES + ("\0" * Answer::MAX_IMAGE_SIZE))
    assert_not answer.images.attach(io: big, filename: "huge.png", content_type: "image/png")
    assert_includes answer.errors[:images], "must be 10 MB or smaller each"
  end

  test "image uploads have a count cap" do
    answer = photo_answer
    files = Array.new(Answer::MAX_IMAGES + 1) { |i| { io: StringIO.new(PNG_BYTES), filename: "p#{i}.png", content_type: "image/png" } }
    assert_not answer.images.attach(files)
    assert_includes answer.errors[:images], Answer::TOO_MANY_IMAGES
  end

  test "valid image uploads attach" do
    answer = photo_answer
    files = Array.new(Answer::MAX_IMAGES) { |i| { io: StringIO.new(PNG_BYTES), filename: "p#{i}.png", content_type: "image/png" } }
    assert answer.images.attach(files)
    assert_equal Answer::MAX_IMAGES, answer.reload.images.count
  end

  private

  def photo_answer
    create_answer(@member, @issue.issue_questions.find_by!(section: "photo_wall"), content: "")
  end

  test "answered scope matches unanswered? for text, blanks and photos" do
    other = @question.issue.issue_questions.where.not(id: @question.id).first
    blank = create_answer(@member, @question, content: " \n ")
    photo = Answer.create!(member: @member, issue_question: other, content: "")
    photo.images.attach(io: StringIO.new(PNG_BYTES), filename: "a.png", content_type: "image/png")

    assert_equal [ photo.id ], Answer.where(id: [ blank.id, photo.id ]).answered.pluck(:id)
    assert blank.unanswered?
    assert_not photo.reload.unanswered?
  end
end
