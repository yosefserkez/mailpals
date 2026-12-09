module BroadcastsHelper
  include TextFormattingHelper

  BODY_TAGS = %w[p br strong em b i del a ul ol li h1 h2 h3 h4 blockquote code pre hr].freeze
  BODY_ATTRIBUTES = %w[href].freeze

  # Mail clients ignore the stylesheet, and premailer can't inline the .prose
  # rules (their :where() selectors), so it inlines only Tailwind's reset.
  # Each tag gets its own inline style instead.
  EMAIL_STYLES = {
    "p" => "margin: 0 0 16px;",
    "h1" => "font-size: 24px; font-weight: 700; line-height: 1.3; margin: 32px 0 12px;",
    "h2" => "font-size: 20px; font-weight: 700; line-height: 1.3; margin: 28px 0 10px;",
    "h3" => "font-size: 17px; font-weight: 600; line-height: 1.4; margin: 24px 0 8px;",
    "h4" => "font-size: 16px; font-weight: 600; line-height: 1.4; margin: 20px 0 8px;",
    "ul" => "list-style-type: disc; padding-left: 24px; margin: 0 0 16px;",
    "ol" => "list-style-type: decimal; padding-left: 24px; margin: 0 0 16px;",
    "li" => "margin: 0 0 6px;",
    "a" => "color: #098b40; text-decoration: underline;",
    "strong" => "font-weight: 700;",
    "b" => "font-weight: 700;",
    "em" => "font-style: italic;",
    "i" => "font-style: italic;",
    "blockquote" => "border-left: 3px solid #e5e7eb; padding-left: 16px; margin: 0 0 16px; color: #4b5563;",
    "code" => "font-family: monospace; font-size: 14px; background: #f3f4f6; padding: 1px 4px; border-radius: 4px;",
    "pre" => "font-family: monospace; font-size: 14px; background: #f3f4f6; padding: 12px; border-radius: 6px; margin: 0 0 16px; white-space: pre-wrap;",
    "hr" => "border: none; border-top: 1px solid #e5e7eb; margin: 24px 0;"
  }.freeze

  # Broadcast bodies are admin-written markdown shown in the admin UI and in
  # mail, so the rendered HTML is sanitized to formatting tags and links.
  def broadcast_body_html(body)
    sanitize(markdown(body.to_s), tags: BODY_TAGS, attributes: BODY_ATTRIBUTES)
  end

  def broadcast_email_body_html(body)
    fragment = Nokogiri::HTML5.fragment(broadcast_body_html(body))
    fragment.css(EMAIL_STYLES.keys.join(",")).each { |node| node["style"] = EMAIL_STYLES[node.name] }
    # The style attributes are ours; the content was sanitized above.
    fragment.to_html.html_safe
  end
end
