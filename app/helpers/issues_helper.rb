module IssuesHelper
  # "Made by Ana, Bob, Cy and Dee": every active member, because the club makes each issue
  # together, with the ones who wrote in this issue first and in bold. Only members the
  # viewer can see (Club#visible_members) are marked; nobody is left out of the line.
  # strong_style: inline styles for email, which has no classes.
  def made_by(issue, visible:, strong_style: nil)
    visible_ids = visible.map(&:id)
    wrote_ids = issue.answered_member_ids & visible_ids
    wrote, quiet = issue.club.members.active.partition { |member| wrote_ids.include?(member.id) }
    names = wrote.map { |member| tag.strong(member.display_name, class: ("font-semibold text-ink" unless strong_style), style: strong_style, data: { wrote: true }) } +
            quiet.map { |member| ERB::Util.html_escape(member.display_name) }
    return "" if names.empty?
    return names.first if names.one?

    safe_join(names[0...-1], ", ") + " and " + names.last
  end
end
