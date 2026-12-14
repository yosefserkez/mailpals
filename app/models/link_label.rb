# The words to show for a link with no player and no preview, read from the URL alone:
#
# - Known sites by what the link is: "Instagram post", "Google Doc", "Post by @nasa on X".
# - Otherwise the words in the path, then the site: "Ufo pentagon report blumenthal ·
#   nytimes.com". IDs, hashes and file extensions are left out.
# - Otherwise just the site: "example.com".
class LinkLabel
  TITLE_LIMIT = 60

  SITES = {
    "instagram.com" => ->(parts) {
      case parts.first
      when "p" then "Instagram post"
      when "reel", "reels" then "Instagram reel"
      when "stories" then "Instagram story"
      when nil, "" then "Instagram"
      else "@#{parts.first} on Instagram"
      end
    },
    "tiktok.com" => ->(parts) { parts.first.to_s.start_with?("@") ? "TikTok by #{parts.first}" : "TikTok video" },
    "vm.tiktok.com" => ->(_) { "TikTok video" },
    "x.com" => ->(parts) { parts[1] == "status" ? "Post by @#{parts.first} on X" : "X" },
    "twitter.com" => ->(parts) { parts[1] == "status" ? "Post by @#{parts.first} on X" : "X" },
    "facebook.com" => ->(_) { "Facebook" },
    "fb.watch" => ->(_) { "Facebook video" },
    "linkedin.com" => ->(parts) { parts.first == "posts" ? "LinkedIn post" : "LinkedIn" },
    "canva.link" => ->(_) { "Canva design" },
    "canva.com" => ->(parts) { parts.first == "design" ? "Canva design" : "Canva" },
    "docs.google.com" => ->(parts) {
      { "document" => "Google Doc", "spreadsheets" => "Google Sheet", "presentation" => "Google Slides",
        "forms" => "Google Form" }.fetch(parts.first, "Google Docs")
    },
    "drive.google.com" => ->(_) { "Google Drive file" },
    "photos.app.goo.gl" => ->(_) { "Google Photos" },
    "photos.google.com" => ->(_) { "Google Photos" },
    "maps.app.goo.gl" => ->(_) { "Google Maps" },
    "goo.gl" => ->(parts) { parts.first == "maps" ? "Google Maps" : "goo.gl" },
    "spotify.link" => ->(_) { "Listen on Spotify" },
    "soundcloud.com" => ->(_) { "Listen on SoundCloud" },
    "on.soundcloud.com" => ->(_) { "Listen on SoundCloud" },
    "bandcamp.com" => ->(_) { "Listen on Bandcamp" },
    "zoom.us" => ->(_) { "Zoom meeting" },
    "meet.google.com" => ->(_) { "Google Meet" },
    "icloud.com" => ->(parts) { parts.first == "photos" || parts.first == "sharedalbum" ? "iCloud photos" : "iCloud" }
  }.freeze

  def self.for(url)
    uri = URI.parse(url.to_s.strip)
    return url.to_s unless uri.is_a?(URI::HTTP) && uri.host.present?

    new(uri).label
  rescue URI::InvalidURIError
    url.to_s
  end

  def initialize(uri)
    @host = uri.host.downcase.delete_prefix("www.").delete_prefix("m.")
    @parts = uri.path.to_s.split("/").reject(&:blank?).map { |part| CGI.unescape(part) }
  end

  def label
    site_label || slug_label || @host
  end

  private

  def site_label
    return "Listen on Bandcamp" if @host.end_with?(".bandcamp.com")
    return "Google Maps" if @host.match?(/\Agoogle\.[a-z.]+\z/) && @parts.first == "maps"

    rule = SITES[@host]
    rule&.call(@parts)
  end

  # The most word-like part of the path, as words, then the site.
  def slug_label
    words = @parts.map { |part| slug_words(part) }.max_by(&:size)
    return unless words && words.size >= 2

    title = words.join(" ").truncate(TITLE_LIMIT, separator: " ")
    "#{title[0].upcase}#{title[1..]} · #{@host}"
  end

  # "ufo-pentagon-report-blumenthal.html" to its words. Drops IDs: anything mixing
  # letters and digits, long numbers and single letters.
  def slug_words(part)
    part.sub(/\.[a-z0-9]{2,5}\z/i, "").split(/[-_+\s]+/).select do |word|
      word.match?(/\A\p{L}{2,}\z/) || word.match?(/\A\d{1,4}\z/)
    end.then { |words| words.count { |word| word.match?(/\p{L}/) } >= 2 ? words : [] }
  end
end
