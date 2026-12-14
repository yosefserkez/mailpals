module TextFormattingHelper
  extend ActiveSupport::Concern

  # Member text (answers, replies) as paragraphs with links. Each link shows a short label
  # (LinkEmbed.label), not the whole URL.
  #
  # media: :web turns a link that sits alone on its line into the provider's player
  # (Spotify, YouTube, Apple Music/Podcasts) or, once its preview is fetched (LinkPreview),
  # a card with its title and picture. media: :email can't run players: a link alone on its
  # line shows a preview card, a YouTube link without one its thumbnail, and the rest stay
  # labelled links.
  def format_and_sanitize_text(text, media: nil)
    return simple_format(link_member_text(text, media)) unless media

    lines = text.to_s.each_line(chomp: true).to_a
    bare = lines.map { |line| line.strip if line.strip.match?(/\Ahttps?:\/\/\S+\z/) }
    previews = LinkPreview.lookup(bare.compact.uniq)

    parts = []
    pending = []
    flush = -> { parts << simple_format(link_member_text(pending.join("\n"), media)) if pending.join.present?; pending = [] }

    lines.each_with_index do |line, index|
      url = bare[index]
      block = url && link_block(url, previews[url], media)
      if block
        flush.call
        parts << block
      else
        pending << line
      end
    end
    flush.call
    safe_join(parts)
  end

  def formatted_date(datetime)
    datetime.strftime("%A, %B #{datetime.day.ordinalize}")
  end

  def markdown(text)
    options = [ :hard_wrap, :autolink, :no_intra_emphasis, :fenced_code_blocks ]
    Markdown.new(text, *options).to_html.html_safe
  end

  private

  def link_member_text(text, media)
    html = if media == :email
      { target: "_blank", rel: "noopener", class: "underline" }
    else
      { target: "_blank", rel: "noopener", class: "link" }
    end
    auto_link(text, html: html) { |url| LinkEmbed.label(url) }
  end

  def link_block(url, preview, media)
    embed = LinkEmbed.for(url)
    preview = nil unless preview&.ready?
    if media == :email
      return link_card_email(url, preview, embed) if preview
      link_embed_email(embed) if embed&.thumbnail_url
    elsif embed
      render "shared/link_embed", embed: embed
    elsif preview
      render "shared/link_card", url: url, preview: preview
    end
  end

  # Only YouTube has a picture to show without a fetch.
  def link_embed_email(embed)
    link = { target: "_blank", rel: "noopener" }
    tag.div(style: "margin: 4px 0 16px;") do
      link_to(image_tag(embed.thumbnail_url, alt: embed.label, width: 480,
                          style: "display: block; width: 100%; max-width: 480px; height: auto; border-radius: 6px;"), embed.url, **link) +
        tag.p(link_to(embed.label, embed.url, **link, style: "color: #{MailerHelper::COLORS[:ink]}; text-decoration: underline;"),
              style: "margin: 6px 0 0; font-family: #{MailerHelper::SANS}; font-size: 14px;")
    end
  end

  # A fetched preview in mail: a table, since mail has no flexbox. A YouTube video keeps
  # its wide thumbnail on top; anything else gets a small square picture on the left.
  def link_card_email(url, preview, embed)
    render "mailer/link_card", url: url, preview: preview, wide: embed&.provider == :youtube
  end
end
