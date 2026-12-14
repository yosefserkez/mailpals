require "test_helper"

class AnswerSubmissionTest < ActiveSupport::TestCase
  # PNG magic bytes, so Active Storage identifies the upload as image/png.
  PNG_BYTES = "\x89PNG\r\n\x1A\n".b + ("\0" * 32)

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

  test "removing one photo keeps the others" do
    answer = photo_answer(photos: 3)
    first, *rest = answer.images.attachments.to_a

    submit({ photo_question.id.to_s => { content: "" } }, photo_ids_to_delete: [ first.id.to_s ])

    assert_equal rest.map(&:id).sort, answer.reload.images.attachments.map(&:id).sort
  end

  test "a removed photo's file is purged after the save" do
    answer = photo_answer(photos: 1)
    blob = answer.images.first.blob

    assert_enqueued_with(job: ActiveStorage::PurgeJob, args: [ blob ]) do
      submit({ photo_question.id.to_s => { content: "" } }, photo_ids_to_delete: [ answer.images.first.id.to_s ])
    end
  end

  test "a full answer can swap a photo: removals count before the limit" do
    answer = photo_answer(photos: Answer::MAX_IMAGES)

    submit({ photo_question.id.to_s => { images: [ png ] } }, photo_ids_to_delete: [ answer.images.first.id.to_s ])

    assert_equal Answer::MAX_IMAGES, answer.reload.images.count
  end

  test "too many photos are refused before any upload" do
    answer = photo_answer(photos: Answer::MAX_IMAGES)

    assert_no_difference -> { ActiveStorage::Blob.count } do
      error = assert_raises(ActiveRecord::RecordInvalid) { submit({ photo_question.id.to_s => { images: [ png ] } }) }
      assert_includes error.record.errors[:images], Answer::TOO_MANY_IMAGES
    end
    assert_equal Answer::MAX_IMAGES, answer.reload.images.count
  end

  test "the empty value a file field sends is ignored" do
    submit({ photo_question.id.to_s => { content: "Words", images: [ "" ] } })
    answer = photo_question.answers.find_by(member: @bob)
    assert_equal "Words", answer.content
    assert_not answer.images.attached?
  end

  # Active Storage uploads after commit by default. A storage outage then left committed
  # photo rows with no file behind them, and the member saw a 500.
  test "a storage failure saves nothing and says what to do" do
    create_answer(@bob, @question, content: "v1")
    failing_upload = ->(*) { raise Errno::ECONNRESET }

    stub_method(ActiveStorage::Blob, :create_and_upload!, failing_upload) do
      assert_no_difference -> { ActiveStorage::Attachment.count } do
        error = assert_raises(ActiveRecord::RecordInvalid) do
          submit({ @question.id.to_s => { content: "v2" }, photo_question.id.to_s => { images: [ png ] } })
        end
        assert_includes error.record.errors[:images], Answer::UPLOAD_FAILED
      end
    end
    assert_equal "v1", @question.answers.find_by(member: @bob).content
  end

  test "the photo file is in storage once the answer is saved" do
    submit({ photo_question.id.to_s => { images: [ png ] } })
    blob = photo_question.answers.find_by(member: @bob).images.first.blob
    assert blob.service.exist?(blob.key)
  end

  test "a bad answer keeps the typed text on the answers it returns" do
    params = ActionController::Parameters.new(answers: {
      @question.id.to_s => { content: "Keep me" },
      photo_question.id.to_s => { images: [ text_file ] }
    })
    submission = AnswerSubmission.from_params(params, member: @bob, issue: @issue)

    assert_raises(ActiveRecord::RecordInvalid) { submission.save! }
    assert_equal "Keep me", submission.answers.find { |a| a.issue_question_id == @question.id }.content
    assert_nil @question.answers.find_by(member: @bob)
  end

  test "draft photos move to the answer on save and keep their files" do
    draft = AnswerDraft.create!(member: @bob, issue_question: photo_question)
    draft.images.attach(io: StringIO.new(PNG_BYTES), filename: "draft.png", content_type: "image/png")
    blob = draft.images.first.blob

    assert_no_enqueued_jobs(only: ActiveStorage::PurgeJob) do
      submit({ photo_question.id.to_s => { content: "" } })
    end
    assert_equal [ blob.id ], photo_question.answers.find_by(member: @bob).images.blobs.ids
    assert_not AnswerDraft.exists?(draft.id)
    assert blob.service.exist?(blob.key)
  end

  test "a save clears the text draft too" do
    AnswerDraft.create!(member: @bob, issue_question: @question, content: "Half done")
    submit({ @question.id.to_s => { content: "Done" } })
    assert_empty AnswerDraft.for(@bob, @issue)
  end

  test "a failed save keeps the draft" do
    draft = AnswerDraft.create!(member: @bob, issue_question: photo_question, content: "Keep")
    assert_raises(ActiveRecord::RecordInvalid) { submit({ photo_question.id.to_s => { images: [ text_file ] } }) }
    assert AnswerDraft.exists?(draft.id)
  end

  test "draft photos count toward the limit" do
    photo_answer(photos: Answer::MAX_IMAGES)
    draft = AnswerDraft.create!(member: @bob, issue_question: photo_question)
    draft.images.attach(io: StringIO.new(PNG_BYTES), filename: "draft.png", content_type: "image/png")

    error = assert_raises(ActiveRecord::RecordInvalid) { submit({ photo_question.id.to_s => { content: "" } }) }
    assert_includes error.record.errors[:images], Answer::TOO_MANY_IMAGES
  end

  test "a file that lies about being a photo is refused" do
    fake = Rack::Test::UploadedFile.new(StringIO.new("%PDF-1.4\n%fake\n"), "image/png", original_filename: "photo.png")
    assert_raises(AnswerPhoto::Invalid) { AnswerPhoto.store!(fake, member: @bob) }
  end

  private

  def photo_question
    @photo_question ||= @issue.issue_questions.find_by!(section: "photo_wall")
  end

  def photo_answer(photos:)
    answer = create_answer(@bob, photo_question, content: "")
    photos.times { |i| answer.images.attach(io: StringIO.new(PNG_BYTES), filename: "photo#{i}.png", content_type: "image/png") }
    answer
  end

  def png
    Rack::Test::UploadedFile.new(StringIO.new(PNG_BYTES), "image/png", original_filename: "photo.png")
  end

  def text_file
    Rack::Test::UploadedFile.new(StringIO.new("just text"), "text/plain", original_filename: "notes.txt")
  end
end
