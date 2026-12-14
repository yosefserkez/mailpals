require "test_helper"

class PhotosHelperTest < ActionView::TestCase
  test "photo_size scales the blob's size down to the display copy" do
    assert_equal [ 1600, 1200 ], photo_size(attachment(3200, 2400))
    assert_equal [ 900, 1600 ], photo_size(attachment(1800, 3200))
    assert_equal [ 800, 600 ], photo_size(attachment(800, 600))
    assert_nil photo_size(attachment(nil, nil))
  end

  private

  def attachment(width, height)
    blob = ActiveStorage::Blob.new(metadata: { "width" => width, "height" => height }.compact)
    ActiveStorage::Attachment.new(blob: blob)
  end
end
