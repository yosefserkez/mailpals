require "test_helper"

class AnswerDraftTest < ActiveSupport::TestCase
  PNG_BYTES = "\x89PNG\r\n\x1A\n".b + ("\0" * 32)

  setup do
    @club = create_club(owner: users(:alice))
    @bob = add_member(@club, users(:bob))
    @issue = current_issue_for(@club)
    @question = question_for(@issue)
    @photo_question = @issue.issue_questions.find_by!(section: "photo_wall")
  end

  def record(answers, photo_ids_to_delete: [])
    AnswerDraft.record!(member: @bob, issue: @issue, answers_params: ActionController::Parameters.new(answers).permit!,
                        photo_ids_to_delete: photo_ids_to_delete)
  end

  test "claim! takes the draft another request made at the same moment" do
    theirs = AnswerDraft.create!(member: @bob, issue_question: @photo_question)
    first = true
    find_by = AnswerDraft.method(:find_by)
    missed_it = ->(*args, **kwargs) { first ? (first = false; nil) : find_by.call(*args, **kwargs) }
    stub_method(AnswerDraft, :find_by, missed_it) do
      assert_equal theirs, AnswerDraft.claim!(member: @bob, issue_question: @photo_question)
    end
  end

  test "words that differ from the saved answer make a draft" do
    create_answer(@bob, @question, content: "Saved")
    record({ @question.id.to_s => { content: "Changed" } })
    assert_equal "Changed", AnswerDraft.find_by(member: @bob, issue_question: @question).content
  end

  test "typing back to the saved answer drops the draft, whatever the line endings" do
    create_answer(@bob, @question, content: "Line one\nLine two")
    record({ @question.id.to_s => { content: "Changed" } })
    record({ @question.id.to_s => { content: "Line one\r\nLine two" } })
    assert_empty AnswerDraft.for(@bob, @issue)
  end

  test "a blank form for an unanswered question makes no draft" do
    record({ @question.id.to_s => { content: "" } })
    assert_empty AnswerDraft.for(@bob, @issue)
  end

  test "clearing a saved answer is a draft" do
    create_answer(@bob, @question, content: "Saved")
    record({ @question.id.to_s => { content: "" } })
    assert_equal "", AnswerDraft.find_by(member: @bob, issue_question: @question).content
  end

  test "a draft remembers only the member's own photos marked for removal" do
    mine = create_answer(@bob, @photo_question, content: "")
    mine.images.attach(io: StringIO.new(PNG_BYTES), filename: "mine.png", content_type: "image/png")
    theirs = create_answer(@club.membership(users(:alice)), @photo_question, content: "")
    theirs.images.attach(io: StringIO.new(PNG_BYTES), filename: "theirs.png", content_type: "image/png")

    record({ @photo_question.id.to_s => {} }, photo_ids_to_delete: [ mine.images.first.id, theirs.images.first.id ])

    assert_equal [ mine.images.first.id.to_s ], AnswerDraft.find_by(member: @bob, issue_question: @photo_question).removed_image_ids
  end

  test "a draft with photos stays when the words match" do
    draft = AnswerDraft.create!(member: @bob, issue_question: @photo_question)
    draft.images.attach(io: StringIO.new(PNG_BYTES), filename: "draft.png", content_type: "image/png")
    record({ @photo_question.id.to_s => { content: "" } })
    assert AnswerDraft.exists?(draft.id)
  end

  test "drafts for issues that went out are stale" do
    draft = AnswerDraft.create!(member: @bob, issue_question: @question, content: "Late")
    assert_not_includes AnswerDraft.stale, draft
    @issue.update_column(:sent_at, Time.current)
    assert_includes AnswerDraft.stale, draft
  end
end
