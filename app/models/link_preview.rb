# The title, description and picture behind a link a member shared, fetched once in the
# background (LinkPreviewJob) so pages and emails never wait on another site. The issue
# page shows a card for a link alone on its line; the email shows one for players too,
# since email can't run them (TextFormattingHelper).
class LinkPreview < ApplicationRecord
  STATUSES = %w[pending ready failed].freeze
  REFRESH_AFTER = 30.days
  RETRY_FAILED_AFTER = 1.day
  MAX_URL_LENGTH = 2000
  MAX_PER_TEXT = 10
  URL = %r{https?://[^\s<>"]+}

  # Sites we never fetch: they block bots, need a login, or answer with a sign-in page or
  # a generic title ("TikTok - Make Your Day") that would make a wrong card. Their links
  # show a LinkLabel ("Canva design"). A host matches itself and its subdomains. Instagram
  # isn't here: posts and reels give a good preview.
  SKIP_HOSTS = %w[
    facebook.com fb.watch threads.net x.com twitter.com t.co tiktok.com linkedin.com
    canva.link canva.com docs.google.com drive.google.com mail.google.com meet.google.com
    zoom.us icloud.com dropbox.com notion.so notion.site
  ].freeze

  validates :status, inclusion: { in: STATUSES }
  validates :url, presence: true, length: { maximum: MAX_URL_LENGTH }

  scope :ready, -> { where(status: "ready") }

  # The links in member text, as auto_link finds them: trailing punctuation isn't part of
  # the link.
  def self.urls_in(text)
    text.to_s.scan(URL).map { |url| url.sub(/[.,;:!?)\]'"]+\z/, "") }
            .select { |url| url.length <= MAX_URL_LENGTH }.uniq.first(MAX_PER_TEXT)
  end

  def self.fetchable?(url)
    host = URI.parse(url).host.to_s.downcase
    host.present? && SKIP_HOSTS.none? { |skip| host == skip || host.end_with?(".#{skip}") }
  rescue URI::InvalidURIError
    false
  end

  # Queues a fetch for each link with no preview yet, or an old one.
  def self.request(urls)
    urls.select { |url| fetchable?(url) }.each do |url|
      preview = find_or_create_by!(url: url)
      LinkPreviewJob.perform_later(preview) if preview.due?
    rescue ActiveRecord::RecordNotUnique
      next # another save made it a moment ago, and queued its fetch
    end
  end

  # Ready previews by URL. A site added to SKIP_HOSTS stops showing cards at once, even
  # for previews fetched before.
  def self.lookup(urls)
    urls = urls.select { |url| fetchable?(url) }
    return {} if urls.empty?

    ready.where(url: urls).index_by(&:url)
  end

  def due?
    return true if fetched_at.nil?

    fetched_at < (status == "failed" ? RETRY_FAILED_AFTER : REFRESH_AFTER).ago
  end

  def ready?
    status == "ready" && title.present?
  end

  def host
    URI.parse(url).host.to_s.delete_prefix("www.")
  rescue URI::InvalidURIError
    ""
  end

  # The site's own name, else its host.
  def site
    site_name.presence || host
  end

  def refresh!
    result = Fetcher.call(url)
    if result&.title.present?
      update!(status: "ready", fetched_at: Time.current, **result.to_h)
    else
      update!(status: "failed", fetched_at: Time.current)
    end
  end
end
