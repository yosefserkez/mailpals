module ClubsHelper
  def section_title(section)
    section_options[section.to_sym][:title]
  end

  def section_options
    options = Club.sections.each_with_object({}) do |section, hash|
      hash[section] = create_option(section, :check_box, "sections")
    end

    options[:questions][:sub_options] = [
      create_option(:default_number_questions, :number_field, "options", options: { min: 1, max: 5 })
    ]

    # Makes sure all sections are included in the options
    raise "Missing section option(s) #{(Club.sections - options.keys)} in ClubsHelper section_options" if (Club.sections - options.keys).present? && Rails.env.development?

    options
  end

  def club_options
    {
      title: create_option("title", :text_field, "options"),
      theme: create_option("theme", :select, "options", options: Club::THEMES.map { |theme| [ theme.capitalize, theme ] }, additional_options: { data: { controller: "theme-switcher", theme_switcher_target: "themeSelect", action: "change->theme-switcher#change" } }),
      sections: create_option("sections", :collection_check_boxes, "options", options: section_options),
      show_stats: create_option("show_stats", :toggle_switch, "options"),
      delivery_frequency: create_option("delivery_frequency", :select, "options", options: format_select_options(Club.delivery_frequencies)),
      delivery_time: create_option("delivery_time", :select, "options", options: format_select_options(Club.delivery_times)),
      delivery_day: create_option("delivery_day", :select, "options", options: format_select_options(Club.delivery_days)),
      timezone: create_option("timezone", :time_zone_select, "options", options: ActiveSupport::TimeZone.all.sort, default: Current.user.timezone)
    }
  end

  # The grey line under a club's name on the clubs list (ClubsList::Line):
  # "Goes out today at 6 pm · Issue #12", "Opens Friday · Issue #13", "Paused".
  # The count to answer sits on the right of the line, not here.
  def club_line_status(line)
    return "Paused" unless line.club.active?
    return "No issue yet" unless line.issue

    if line.open
      "Goes out #{going_out(line.issue.deliver_at)} · #{line.issue.title}"
    else
      "Opens #{going_out(line.issue.open_at, clock: false)} · #{line.issue.title}"
    end
  end

  # When something happens, said like a friend would: "today at 6 pm", "tomorrow at 9:30 am",
  # "Friday", "Jan 4", "Jan 4, 2028". Reads in the request's zone (the member's).
  def going_out(time, clock: true)
    time = time.in_time_zone
    today = Time.zone.today
    days = (time.to_date - today).to_i
    at = clock ? " at #{clock_time(time)}" : ""

    if days == 0 then "today#{at}"
    elsif days == 1 then "tomorrow#{at}"
    elsif days.between?(2, 6) then time.strftime("%A")
    elsif time.year == today.year then time.strftime("%b %-d")
    else time.strftime("%b %-d, %Y")
    end
  end

  # When something went out: "today", "yesterday", "Monday", "Dec 1", "Dec 1, 2025".
  def went_out(time)
    time = time.in_time_zone
    today = Time.zone.today
    days = (today - time.to_date).to_i

    if days <= 0 then "today"
    elsif days == 1 then "yesterday"
    elsif days <= 6 then time.strftime("%A")
    elsif time.year == today.year then time.strftime("%b %-d")
    else time.strftime("%b %-d, %Y")
    end
  end

  # "Ann", "Ann and Ben", "Ann, Ben and Cat", "Ann, Ben and 3 others".
  def first_names(names)
    return names.to_sentence(last_word_connector: " and ") if names.size <= 3

    "#{names.first(2).join(", ")} and #{names.size - 2} others"
  end

  # "6 pm", "9:30 am".
  def clock_time(time)
    time.strftime(time.min.zero? ? "%-l %P" : "%-l:%M %P")
  end

  private

  def create_option(key, field_type, translation_prefix, additional_options = {})
    {
      key: key,
      title: t("clubs.#{translation_prefix}.#{key}.title"),
      description: t("clubs.#{translation_prefix}.#{key}.description"),
      field_type: field_type
    }.merge(additional_options)
  end

  def format_select_options(options)
    options.map { |key, value| [ key.capitalize, value ] }
  end

  def render_sub_options(form, sub_options)
    return unless sub_options.present?

    content_tag :div, class: "ml-6" do
      sub_options.map do |sub|
        content_tag :p, class: "flex flex-col gap-1" do
          form.send(sub[:field_type], sub[:key], class: "", **sub[:options]) +
            form.label(sub[:key], sub[:title], class: "subtitle italic")
        end
      end.join.html_safe
    end
  end
end
