# Fetches the title, description, site name and picture for one URL. Member text is
# untrusted, so every request goes through SsrfFilter: public addresses only, checked
# again on each redirect, and the connection pinned to the address it checked. Bodies
# stop at MAX_BYTES (the <head> comes first) and every wait has a timeout.
#
# YouTube answers its oEmbed endpoint but often shows a consent page to servers, so it
# goes through oEmbed. Everything else (Spotify, Apple Music, news, blogs) reads Open
# Graph and Twitter card tags, then <title>.
class LinkPreview::Fetcher
  Result = Data.define(:title, :description, :site_name, :image_url)

  MAX_BYTES = 512.kilobytes
  MAX_REDIRECTS = 4
  TIMEOUT = 5
  DEADLINE = 10 # seconds for the whole fetch: a site that sends a byte at a time stops here
  USER_AGENT = "Mozilla/5.0 (compatible; MailPalsBot/1.0; +https://mailpals.net)"
  TITLE_LENGTH = 150
  # Titles of pages that stand in front of the real one: logins, bot checks, errors.
  JUNK_TITLE = /\A(sign[\s-]?in|log[\s-]?in|just\sa\smoment|attention\srequired|access\sdenied|page\snot\sfound|
                  403|404|429|too\smany\srequests|robot\scheck|are\syou\sa\srobot|security\scheck|verify\syou\sare\shuman)\b/ix
  DESCRIPTION_LENGTH = 200
  ERRORS = [ SsrfFilter::Error, SocketError, SystemCallError, IOError, Timeout::Error, OpenSSL::SSL::SSLError,
             Net::HTTPBadResponse, Zlib::Error, URI::Error, JSON::ParserError, ArgumentError ].freeze

  def self.call(url)
    new(url).call
  end

  def initialize(url)
    @url = url
  end

  def call
    embed = LinkEmbed.for(@url)
    embed&.provider == :youtube ? youtube(embed) : html_page
  rescue *ERRORS => error
    Rails.logger.info "LinkPreview::Fetcher: #{@url}: #{error.class}: #{error.message}"
    nil
  end

  private

  def youtube(embed)
    body = get("https://www.youtube.com/oembed?format=json&url=#{CGI.escape(@url)}", accept: "application/json")
    return unless body

    data = JSON.parse(body)
    build(title: data["title"], description: data["author_name"], site_name: "YouTube", image_url: embed.thumbnail_url)
  end

  def html_page
    body = get(@url, accept: "text/html,application/xhtml+xml")
    return unless body

    doc = Nokogiri::HTML(body)
    meta = ->(*names) { names.lazy.filter_map { |name| doc.at_css(%(meta[property="#{name}"], meta[name="#{name}"]))&.[]("content").presence }.first }
    build(title: meta.call("og:title", "twitter:title") || doc.at_css("title")&.text,
          description: meta.call("og:description", "twitter:description", "description"),
          site_name: meta.call("og:site_name"),
          image_url: absolute_image(meta.call("og:image:secure_url", "og:image", "twitter:image", "twitter:image:src")))
  end

  # The body of a 2xx response of the given type, up to MAX_BYTES, else nil.
  def get(url, accept:)
    body = +""
    ok = false
    started = Process.clock_gettime(Process::CLOCK_MONOTONIC)
    catch(:enough) do
      SsrfFilter.get(url, max_redirects: MAX_REDIRECTS, headers: { "User-Agent" => USER_AGENT, "Accept" => accept },
                          http_options: { open_timeout: TIMEOUT, read_timeout: TIMEOUT, write_timeout: TIMEOUT, ssl_timeout: TIMEOUT }) do |response|
        next unless response.is_a?(Net::HTTPSuccess) && response.content_type.to_s.match?(/html|json/)

        ok = true
        response.read_body do |chunk|
          body << chunk
          throw :enough if body.bytesize >= MAX_BYTES
          throw :enough if Process.clock_gettime(Process::CLOCK_MONOTONIC) - started > DEADLINE
        end
      end
    end
    body.force_encoding(Encoding::UTF_8).scrub("") if ok
  end

  def absolute_image(src)
    return if src.blank?

    image = URI.join(@url, src.strip)
    square_apple_art(image)
    image.to_s if image.is_a?(URI::HTTPS) && image.to_s.length <= LinkPreview::MAX_URL_LENGTH
  rescue URI::Error
    nil
  end

  # Apple's og:image is a 1200x630 banner with the cover small in the middle. Its image
  # server crops the same art square when the last part of the path asks for it.
  def square_apple_art(image)
    return unless image.host.to_s.end_with?(".mzstatic.com")

    image.path = image.path.sub(%r{/\d+x\d+[a-z-]*(?:-\d+)?\.(jpg|png|webp)\z}, "/600x600bb.jpg")
  end

  def build(title:, description:, site_name:, image_url:)
    clean = ->(text, length) { CGI.unescapeHTML(text.to_s).squish.truncate(length).presence }
    # Apple: "Sinnerman by Tutankhamun on Apple Music", site "Apple Music - Web Player".
    # Apple writes them with no-break spaces.
    title = title.to_s.sub(/[[:space:]]+on[[:space:]]+Apple[[:space:]]+(Music|Podcasts)[[:space:]]*\z/, "")
    site_name = site_name.to_s.sub(/[[:space:]]+-[[:space:]]+Web[[:space:]]+Player\z/, "")
    title = nil if title.to_s.squish.match?(JUNK_TITLE)
    Result.new(title: clean.call(title, TITLE_LENGTH), description: clean.call(description, DESCRIPTION_LENGTH),
               site_name: clean.call(site_name, 60), image_url: image_url)
  end
end
