require "test_helper"

class LinkPreviewTest < ActiveSupport::TestCase
  include ActiveJob::TestHelper

  test "finds links in text and leaves off trailing punctuation" do
    text = "Listen: https://open.spotify.com/track/abc, then (https://example.com/a). Again https://example.com/a"

    assert_equal [ "https://open.spotify.com/track/abc", "https://example.com/a" ], LinkPreview.urls_in(text)
  end

  test "request queues one fetch per new link" do
    assert_enqueued_jobs 2, only: LinkPreviewJob do
      LinkPreview.request([ "https://example.com/a", "https://example.com/b" ])
    end
    assert_no_enqueued_jobs(only: LinkPreviewJob) do
      LinkPreview.where(url: "https://example.com/a").update_all(status: "ready", fetched_at: 1.day.ago)
      LinkPreview.where(url: "https://example.com/b").update_all(status: "failed", fetched_at: 1.hour.ago)
      LinkPreview.request([ "https://example.com/a", "https://example.com/b" ])
    end
  end

  test "never fetches a skipped site or its subdomains" do
    assert_no_enqueued_jobs(only: LinkPreviewJob) do
      LinkPreview.request([ "https://www.tiktok.com/t/ZPNHMsnHa/", "https://canva.link/xyz", "https://docs.google.com/document/d/1" ])
    end
    assert_not LinkPreview.exists?
    assert LinkPreview.fetchable?("https://nottiktok.com/a")
    assert LinkPreview.fetchable?("https://www.instagram.com/p/abc/")
  end

  test "a preview fetched before its site was skipped shows no card" do
    LinkPreview.create!(url: "https://www.tiktok.com/t/abc/", status: "ready", title: "TikTok - Make Your Day")

    assert_empty LinkPreview.lookup([ "https://www.tiktok.com/t/abc/" ])
  end

  test "a failed fetch is tried again after a day, a good one after a month" do
    assert LinkPreview.new(status: "failed", fetched_at: 2.days.ago).due?
    assert_not LinkPreview.new(status: "ready", fetched_at: 2.days.ago).due?
    assert LinkPreview.new(status: "ready", fetched_at: 31.days.ago).due?
  end

  test "refresh! stores what the fetcher found, or marks the link failed" do
    preview = LinkPreview.create!(url: "https://example.com/a")
    result = LinkPreview::Fetcher::Result.new(title: "A page", description: "About it", site_name: "Example", image_url: "https://example.com/a.jpg")

    stub_method(LinkPreview::Fetcher, :call, ->(_url) { result }) { preview.refresh! }
    assert preview.ready?
    assert_equal "A page", preview.title

    stub_method(LinkPreview::Fetcher, :call, ->(_url) { nil }) { preview.refresh! }
    assert_equal "failed", preview.status
  end

  test "saving an answer with a link queues its preview" do
    club = create_club(owner: users(:alice))
    member = club.membership(users(:alice))

    assert_enqueued_jobs 1, only: LinkPreviewJob do
      create_answer(member, question_for(current_issue_for(club)), content: "Try https://example.com/song")
    end
    assert LinkPreview.exists?(url: "https://example.com/song")
  end
end
