# Our hand-drawn pictures, in place of emoji (DESIGN.md, "Doodles"). Each one is an SVG in
# app/assets/doodles: ink lines in the text colour (currentColor), so it follows light and
# dark, over a soft red patch printed a little off, like a risograph. The web inlines the
# SVG; email uses the PNG copy in app/assets/images/doodles (MailerHelper#email_doodle),
# and pushes the tile in public/icons/doodles. Remake both with script/doodle_pngs.js.
module DoodlesHelper
  DIR = Rails.root.join("app/assets/doodles")
  NAMES = Dir[DIR.join("*.svg")].map { |path| File.basename(path, ".svg") }.sort.freeze

  # The doodle for each club section: same name as the section.
  def self.for_section(section)
    section.to_s if NAMES.include?(section.to_s)
  end

  def self.svg(name)
    name = name.to_s
    raise ArgumentError, "No doodle called #{name.inspect}" unless NAMES.include?(name)

    @svgs ||= {}
    return File.read(DIR.join("#{name}.svg")) unless Rails.env.production?

    @svgs[name] ||= File.read(DIR.join("#{name}.svg")).freeze
  end

  # doodle "crickets" → a 1.5em picture that sits on the text's line. Pass class: to size
  # it ("h-12 w-12"). Decorative: the words beside it say what it means. Pass label: when
  # it stands alone.
  def doodle(name, class: nil, label: nil)
    classes = [ "doodle", binding.local_variable_get(:class) ].compact.join(" ")
    svg = DoodlesHelper.svg(name)
    attributes = %(class="#{ERB::Util.html_escape(classes)}")
    attributes += label ? %( role="img" aria-label="#{ERB::Util.html_escape(label)}") : ""
    svg = svg.sub(' aria-hidden="true"', "") if label
    svg.sub("<svg ", "<svg #{attributes} ").html_safe
  end

  # A section's title with its doodle: "Photo Wall" with the camera.
  def section_heading(section)
    title = t("clubs.sections.#{section}.title")
    name = DoodlesHelper.for_section(section)
    return title unless name

    safe_join([ doodle(name), title ], " ")
  end
end
