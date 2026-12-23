# Where a visitor came from, so we can tell which pages and posts bring people. It's
# read from the first page a signed-out visitor opens, kept in their session, and saved on
# the user at sign-up (users.signup_source, users.signup_page).
#
# It keeps the other site's host, never its full address, and our page without anything
# that could name a club or hold a token.
class SignupSource < Data.define(:source, :page)
  INVITATION = "invitation" # an emailed invitation (MemberInvitation)
  INVITE_LINK = "invite link"
  DIRECT = "direct"
  MAX_LENGTH = 60
  # Public pages whose whole path is worth keeping. Any other path keeps its first part.
  PUBLIC_PAGES = %r{\A/(?:guides|questions)/[a-z0-9-]+\z}

  def self.from(request)
    new(source: source_for(request), page: page_for(request.path))
  end

  # What the session holds, checked again on the way out.
  def self.load(stored)
    stored = stored.to_h
    new(source: clean(stored["source"]) || DIRECT, page: stored["page"].to_s.first(MAX_LENGTH).presence)
  end

  def self.source_for(request)
    return INVITE_LINK if request.path.start_with?("/join/")

    query = request.query_parameters
    clean(query["utm_source"]) || clean(query["ref"]) || referring_host(request) || DIRECT
  end

  def self.page_for(path)
    path = path.chomp("/")
    return "/" if path.empty?

    path.match?(PUBLIC_PAGES) ? path.first(MAX_LENGTH) : "/#{path.split("/")[1].to_s.first(MAX_LENGTH - 1)}"
  end

  # Anyone can put anything in a link, and an admin reads this.
  def self.clean(value)
    return unless value.is_a?(String)

    value.scrub("").downcase.gsub(/[^a-z0-9 ._-]/, "").strip.first(MAX_LENGTH).presence
  end

  def self.referring_host(request)
    host = URI.parse(request.referer.to_s).host.to_s.downcase.delete_prefix("www.")
    clean(host) unless host == request.host.delete_prefix("www.")
  rescue URI::InvalidURIError
    nil
  end
  private_class_method :source_for, :page_for, :clean, :referring_host

  def to_session = { "source" => source, "page" => page }

  def to_user = { signup_source: source, signup_page: page }
end
