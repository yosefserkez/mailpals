module TextFormattingHelper
  extend ActiveSupport::Concern

  # Member text (answers, replies) as paragraphs with links. Each link shows a short label
  # (LinkEmbed.label), not the whole URL.
  #
  # media: :web and :email turn a link that sits alone on its line into something richer
  # (link_block): a compact player, a video card that plays when tapped, or a preview
  # card (LinkPreview). Email can't run players, so it shows cards only.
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

  # What a link alone on its line becomes. Nothing big: a compact player in place (web),
  # a video as a card that plays when tapped (web), else a card from its preview, else
  # nil, which leaves it a labelled link.
  def link_block(url, preview, media)
    embed = LinkEmbed.for(url)
    preview = nil unless preview&.ready?
    # A video has a card before its preview is fetched: YouTube's thumbnail is known.
    card = preview || (LinkPreview.new(url: url, title: embed.label, site_name: LinkEmbed::PROVIDERS[embed.provider], image_url: embed.thumbnail_url) if embed&.video?)

    if media == :email
      render "mailer/link_card", url: url, preview: card, video: embed&.video? if card
    elsif embed&.player?
      render "shared/link_embed", embed: embed
    elsif card
      render "shared/link_card", url: url, preview: card, play: (embed.autoplay_url if embed&.video?)
    end
  end
end
