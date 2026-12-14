require "test_helper"

class ActiveStorageMissingFileTest < ActiveJob::TestCase
  # A photo removed a moment after it was picked, or saved with no file before the
  # storage fix, still has analyze and resize jobs queued. They can't succeed, so they
  # drop out instead of piling up as failed jobs.
  setup do
    @blob = ActiveStorage::Blob.create_and_upload!(io: file_fixture_or_png, filename: "gone.png", content_type: "image/png")
    @blob.service.delete(@blob.key)
  end

  test "analyzing a photo whose file is gone drops the job" do
    assert_nothing_raised { ActiveStorage::AnalyzeJob.perform_now(@blob) }
    assert_not @blob.reload.analyzed?
  end

  test "resizing a photo whose file is gone drops the job" do
    assert_nothing_raised { ActiveStorage::TransformJob.perform_now(@blob, resize_to_limit: [ 100, 100 ]) }
  end

  test "an answer photo whose file is gone drops out of the answer" do
    club = create_club(owner: users(:alice))
    answer = create_answer(club.membership(users(:alice)), question_for(current_issue_for(club)), content: "")
    answer.images.attach(@blob)
    kept = ActiveStorage::Blob.create_and_upload!(io: file_fixture_or_png, filename: "kept.png", content_type: "image/png")
    answer.images.attach(kept)

    ActiveStorage::AnalyzeJob.perform_now(@blob)

    assert_equal [ kept ], answer.reload.images.map(&:blob)
    assert_not ActiveStorage::Blob.exists?(@blob.id)
  end

  test "a photo-only answer with its only file gone stops counting as answered" do
    club = create_club(owner: users(:alice))
    answer = create_answer(club.membership(users(:alice)), question_for(current_issue_for(club)), content: "")
    answer.images.attach(@blob)

    ActiveStorage::AnalyzeJob.perform_now(@blob)

    assert_not answer.reload.images.attached?
    assert_not Answer.answered.exists?(answer.id)
  end

  test "a draft photo whose file is gone drops out of the draft" do
    club = create_club(owner: users(:alice))
    draft = AnswerDraft.claim!(member: club.membership(users(:alice)), issue_question: question_for(current_issue_for(club)))
    draft.images.attach(@blob)

    ActiveStorage::AnalyzeJob.perform_now(@blob)

    assert_not draft.reload.images.attached?
  end

  private

  def file_fixture_or_png
    StringIO.new(Base64.decode64("iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAYAAAAfFcSJAAAADUlEQVR42mNkYPhfDwAChwGA60e6kgAAAABJRU5ErkJggg=="))
  end
end
