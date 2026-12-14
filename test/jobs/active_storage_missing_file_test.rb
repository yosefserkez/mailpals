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

  private

  def file_fixture_or_png
    StringIO.new(Base64.decode64("iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAYAAAAfFcSJAAAADUlEQVR42mNkYPhfDwAChwGA60e6kgAAAABJRU5ErkJggg=="))
  end
end
