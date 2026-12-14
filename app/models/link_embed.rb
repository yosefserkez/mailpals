# Reads a URL in an answer: a short label for any link, and for Spotify, YouTube, Apple
# Music and Apple Podcasts the provider's player. Pure parsing: nothing is fetched, so
# rendering never waits on another site. YouTube thumbnails have a fixed address, so the
# email can show one without a fetch.
class LinkEmbed < Data.define(:provider, :url, :embed_url, :height, :label, :thumbnail_url)
  LABEL_PATH_LIMIT = 32

  PROVIDERS = {
    spotify: "Spotify", youtube: "YouTube", apple_music: "Apple Music", apple_podcasts: "Apple Podcasts"
  }.freeze

  # Other sites people share music from: a label, no player.
  LABEL_ONLY = {
    "spotify.link" => "Listen on Spotify", "soundcloud.com" => "Listen on SoundCloud",
    "on.soundcloud.com" => "Listen on SoundCloud", "bandcamp.com" => "Listen on Bandcamp"
  }.freeze

  YOUTUBE_HOSTS = %w[youtube.com www.youtube.com m.youtube.com music.youtube.com].freeze
  YOUTUBE_ID = /\A[\w-]{11}\z/

  # The player for a URL, or nil when it isn't one we embed.
  def self.for(url)
    uri = parse(url)
    return unless uri

    spotify(uri) || youtube(uri) || apple(uri)
  end

  # The words to show for a link: the provider for a player link, else the site and the
  # start of its path, never the query string.
  def self.label(url)
    if (embed = self.for(url))
      return embed.label
    end

    uri = parse(url)
    return url.to_s unless uri

    host = uri.host.delete_prefix("www.")
    return LABEL_ONLY[host] if LABEL_ONLY[host]
    return "Listen on Bandcamp" if host.end_with?(".bandcamp.com")

    path = CGI.unescape(uri.path.to_s).delete_suffix("/")
    path = "#{path[0, LABEL_PATH_LIMIT]}…" if path.length > LABEL_PATH_LIMIT
    "#{host}#{path}"
  end

  def self.parse(url)
    uri = URI.parse(url.to_s.strip)
    uri if uri.is_a?(URI::HTTP) && uri.host.present?
  rescue URI::InvalidURIError
    nil
  end

  def self.spotify(uri)
    return unless uri.host == "open.spotify.com"

    match = uri.path.match(%r{\A/(?:intl-[a-z-]+/)?(track|album|playlist|episode|show|artist)/([A-Za-z0-9]+)})
    return unless match

    kind, id = match.captures
    new(provider: :spotify, url: uri.to_s, embed_url: "https://open.spotify.com/embed/#{kind}/#{id}",
        height: %w[track episode].include?(kind) ? 80 : 152, label: "Listen on Spotify", thumbnail_url: nil)
  end

  def self.youtube(uri)
    host = uri.host.downcase
    query = Rack::Utils.parse_query(uri.query.to_s)
    id =
      if host == "youtu.be"
        uri.path.delete_prefix("/")
      elsif YOUTUBE_HOSTS.include?(host)
        uri.path == "/watch" ? query["v"] : uri.path[%r{\A/(?:shorts|live|embed)/([\w-]+)}, 1]
      end
    return unless id.to_s.match?(YOUTUBE_ID)

    start = youtube_seconds(query["t"] || query["start"])
    embed_url = "https://www.youtube-nocookie.com/embed/#{id}#{"?start=#{start}" if start}"
    new(provider: :youtube, url: uri.to_s, embed_url: embed_url, height: nil, label: "Watch on YouTube",
        thumbnail_url: "https://i.ytimg.com/vi/#{id}/hqdefault.jpg")
  end

  # "90", "90s" or "1m30s" to 90.
  def self.youtube_seconds(value)
    match = value.to_s.match(/\A(?:(\d+)h)?(?:(\d+)m)?(?:(\d+)s?)?\z/)
    return unless match && value.present?

    hours, minutes, seconds = match.captures.map(&:to_i)
    total = hours * 3600 + minutes * 60 + seconds
    total if total.positive?
  end

  # music.apple.com/us/album/sinnerman/1711629053?i=1711629453 and
  # podcasts.apple.com/us/podcast/some-show/id123?i=456. The embed is the same path on
  # embed.<host>; ?i= picks one song or episode, which gets the short player.
  def self.apple(uri)
    provider, kinds = { "music.apple.com" => [ :apple_music, %w[album playlist song] ],
                        "podcasts.apple.com" => [ :apple_podcasts, %w[podcast] ] }[uri.host]
    return unless provider

    _country, kind, slug, id = uri.path.delete_prefix("/").split("/")
    return unless kinds.include?(kind) && id.present?

    single = Rack::Utils.parse_query(uri.query.to_s)["i"].presence
    embed_url = "https://embed.#{uri.host}#{uri.path}#{"?i=#{single}" if single}"
    title = CGI.unescape(slug.to_s).split("-").map(&:capitalize).join(" ")
    service = PROVIDERS.fetch(provider)
    new(provider: provider, url: uri.to_s, embed_url: embed_url, height: single || kind == "song" ? 175 : 450,
        label: title.present? ? "#{title} · #{service}" : "Listen on #{service}", thumbnail_url: nil)
  end

  private_class_method :parse, :spotify, :youtube, :youtube_seconds, :apple
end
