module MailerHelper
  include TextFormattingHelper

  # The design system's light colours, as hex: mail clients can't read the CSS variables
  # the web uses (DESIGN.md, "Email"). Mail views write these inline, never Tailwind
  # colour classes and never var(--…).
  COLORS = {
    paper: "#f3ebd8",
    sheet: "#fdf8ec",
    ink: "#1f1c18",
    muted: "#6a645a",
    faint: "#8c8579",
    rule: "#e6dcc5",
    accent: "#b8262f",
    action: "#1f1c18",
    action_ink: "#fdf8ec",
    success: "#1b7040",
    highlight: "#fbefc4"
  }.freeze

  # A doodle in an email: its PNG copy (DoodlesHelper), since mail clients don't show SVG.
  # Light only, like every email. Decorative: alt is empty, the words beside it carry it.
  def email_doodle(name, size: 24)
    raise ArgumentError, "No doodle called #{name.inspect}" unless DoodlesHelper::NAMES.include?(name.to_s)

    tag.img(src: image_url("doodles/#{name}.png"), alt: "", width: size, height: size,
            style: "display: inline-block; width: #{size}px; height: #{size}px; vertical-align: middle; border: 0; margin: 0 6px 0 0;")
  end

  # Georgia stands in for Source Serif 4: every mail client has it.
  SERIF = "Georgia, 'Times New Roman', serif".freeze
  SANS = "-apple-system, BlinkMacSystemFont, 'Segoe UI', Helvetica, Arial, sans-serif".freeze

  # "Answers from Ana, Bob and Cy, and 4 photos." The newsletter's first line and its
  # inbox preview.
  def issue_summary_line(names, photo_count)
    return "This issue went out quiet." if names.empty?

    line = "Answers from #{names.to_sentence}"
    line += ", and #{pluralize(photo_count, "photo")}" if photo_count.positive?
    "#{line}."
  end

  # A date as the member reads it. Pass Member#time_zone: a UTC date can be a day off.
  def email_date(time, zone, format = "%B %-d, %Y")
    time.in_time_zone(zone).strftime(format)
  end

  # "Friday, December 18 at 8:59 AM PST", in the member's zone.
  def email_time(time, zone)
    email_date(time, zone, "%A, %B %-d at %-l:%M %p %Z")
  end
end
