require "test_helper"

class LinkPreviewJobTest < ActiveJob::TestCase
  test "fetches one at a time, after other jobs, so emails never wait on it" do
    job = LinkPreviewJob.new(LinkPreview.create!(url: "https://example.com/a"))

    assert_equal 10, job.priority
    assert_equal 1, LinkPreviewJob.concurrency_limit
    assert_equal "LinkPreviewJob/link-preview-fetch", job.concurrency_key
  end

  test "skips a preview that isn't due" do
    preview = LinkPreview.create!(url: "https://example.com/a", status: "ready", title: "A", fetched_at: 1.hour.ago)

    stub_method(LinkPreview::Fetcher, :call, ->(_url) { flunk "fetched a fresh preview" }) do
      LinkPreviewJob.perform_now(preview)
    end
  end
end
