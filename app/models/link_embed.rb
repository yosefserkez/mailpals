# Reads a URL in an answer: a short label for any link, and the provider's player when it
# stays small. MailPals isn't a media player: a player shows only when it's compact
# (Spotify's one-line player, an Apple song or episode). Videos (YouTube, Vimeo) start as
# a card and load their player only when tapped (video?). Anything bigger, an Apple album
# or a TikTok, is a card or a label that links out. Pure parsing: nothing is fetched, so
# rendering never waits on another site. YouTube thumbnails have a fixed address, so a
# card can show one before any fetch.
class LinkEmbed < Data.define(:provider, :url, :embed_url, :height, :label, :thumbnail_url)
  PROVIDERS = {
    spotify: "Spotify", youtube: "YouTube", vimeo: "Vimeo", apple_music: "Apple Music", apple_podcasts: "Apple Podcasts"
  }.freeze
  VIDEOS = %i[youtube vimeo].freeze
  SPOTIFY_HEIGHT = 80 # the one-line player, for every kind
  APPLE_SINGLE_HEIGHT = 175

  YOUTUBE_HOSTS = %w[youtube.com www.youtube.com m.youtube.com music.youtube.com].freeze
  YOUTUBE_ID = /\A[\w-]{11}\z/

  # The player for a URL, or nil when it isn't one we embed.
  def self.for(url)
    uri = parse(url)
    return unless uri

    spotify(uri) || youtube(uri) || vimeo(uri) || apple(uri)
  end

  # A video: a card first, its player only after a tap.
  def video?
    VIDEOS.include?(provider)
  end

  # A small player that shows in place, with no tap.
  def player?
    embed_url.present? && !video?
  end

  # The video's player, set to start, for after the tap.
  def autoplay_url
    "#{embed_url}#{embed_url.include?('?') ? '&' : '?'}autoplay=1"
  end

  # The words to show for a link: the provider for a player link, else LinkLabel, which
  # reads the URL. Never the query string.
  def self.label(url)
    self.for(url)&.label || LinkLabel.for(url)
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
        height: SPOTIFY_HEIGHT, label: "Listen on Spotify", thumbnail_url: nil)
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
        thumbnail_url: "https://i.ytimg.com/vi/#{id}/mqdefault.jpg")
  end

  def self.vimeo(uri)
    id =
      case uri.host
      when "vimeo.com", "www.vimeo.com" then uri.path[%r{\A/(\d+)\z}, 1]
      when "player.vimeo.com" then uri.path[%r{\A/video/(\d+)}, 1]
      end
    return unless id

    new(provider: :vimeo, url: uri.to_s, embed_url: "https://player.vimeo.com/video/#{id}", height: nil,
        label: "Watch on Vimeo", thumbnail_url: nil)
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
  # embed.<host>; ?i= picks one song or episode. Only those get a player: a whole album or
  # show is 450px tall, so it stays a card or a label.
  def self.apple(uri)
    provider, kinds = { "music.apple.com" => [ :apple_music, %w[album playlist song] ],
                        "podcasts.apple.com" => [ :apple_podcasts, %w[podcast] ] }[uri.host]
    return unless provider

    _country, kind, slug, id = uri.path.delete_prefix("/").split("/")
    return unless kinds.include?(kind) && id.present?

    single = Rack::Utils.parse_query(uri.query.to_s)["i"].presence
    embed_url = "https://embed.#{uri.host}#{uri.path}#{"?i=#{single}" if single}" if single || kind == "song"
    title = CGI.unescape(slug.to_s).split("-").map(&:capitalize).join(" ")
    service = PROVIDERS.fetch(provider)
    new(provider: provider, url: uri.to_s, embed_url: embed_url, height: embed_url && APPLE_SINGLE_HEIGHT,
        label: title.present? ? "#{title} · #{service}" : "Listen on #{service}", thumbnail_url: nil)
  end

  private_class_method :parse, :spotify, :youtube, :vimeo, :youtube_seconds, :apple
end
