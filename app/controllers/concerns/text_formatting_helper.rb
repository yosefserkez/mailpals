module TextFormattingHelper
  extend ActiveSupport::Concern

  # Member text (answers, replies) as paragraphs with links. Each link shows a short label
  # (LinkEmbed.label), not the whole URL.
  #
  # media: :web turns a Spotify, YouTube or Apple Music/Podcasts link that sits alone on
  # its line into the provider's player. media: :email can't run players: a YouTube link
  # alone on its line shows its thumbnail, and the rest stay labelled links.
  def format_and_sanitize_text(text, media: nil)
    return simple_format(link_member_text(text, media)) unless media

    parts = []
    lines = []
    flush = -> { parts << simple_format(link_member_text(lines.join("\n"), media)) if lines.join.present?; lines = [] }

    text.to_s.each_line(chomp: true) do |line|
      embed = LinkEmbed.for(line) if line.strip.match?(/\Ahttps?:\/\/\S+\z/)
      block = embed && link_embed_block(embed, media)
      if block
        flush.call
        parts << block
      else
        lines << line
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

  def link_embed_block(embed, media)
    media == :email ? link_embed_email(embed) : link_embed_web(embed)
  end

  # Only YouTube has a picture to show without a fetch.
  def link_embed_email(embed)
    return unless embed.thumbnail_url

    link = { target: "_blank", rel: "noopener" }
    tag.div(style: "margin: 4px 0 16px;") do
      link_to(image_tag(embed.thumbnail_url, alt: embed.label, width: 480,
                          style: "display: block; width: 100%; max-width: 480px; height: auto; border-radius: 6px;"), embed.url, **link) +
        tag.p(link_to(embed.label, embed.url, **link, style: "color: #{MailerHelper::COLORS[:ink]}; text-decoration: underline;"),
              style: "margin: 6px 0 0; font-family: #{MailerHelper::SANS}; font-size: 14px;")
    end
  end

  def link_embed_web(embed)
    render "shared/link_embed", embed: embed
  end
end
