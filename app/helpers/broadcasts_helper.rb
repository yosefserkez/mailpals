module BroadcastsHelper
  include TextFormattingHelper

  BODY_TAGS = %w[p br strong em b i del a ul ol li h1 h2 h3 h4 blockquote code pre hr].freeze
  BODY_ATTRIBUTES = %w[href].freeze

  # Broadcast bodies are admin-written markdown shown in the admin UI and in
  # mail, so the rendered HTML is sanitized to formatting tags and links.
  def broadcast_body_html(body)
    sanitize(markdown(body.to_s), tags: BODY_TAGS, attributes: BODY_ATTRIBUTES)
  end
end
