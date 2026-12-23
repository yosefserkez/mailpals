# The clubs list on home. Pending invites go at the top. Then one line per club in a
# fixed order: clubs with an open issue, soonest delivery first, then the other active
# clubs by their next issue, then paused clubs (folded away at the end).
class ClubsList
  # issue is the open issue, else the next one. left counts the open issue's questions
  # still to answer (nil when no issue is open), and question is the first of them. sat_out
  # is true when the member sits the open issue out (IssueSkip).
  Line = Data.define(:club, :member, :issue, :open, :left, :question, :sat_out) do
    def initialize(sat_out: false, **) = super
  end

  def initialize(user, up_next)
    @user = user
    @up_next = up_next
  end

  def pending
    @pending ||= memberships.reject(&:active?).map(&:club).sort_by(&:title)
  end

  def lines
    @lines ||= begin
      open, rest = active_lines.partition(&:open)
      open.sort_by { |line| [ line.issue.deliver_at, line.club.title ] } +
        rest.sort_by { |line| [ line.issue ? 0 : 1, line.issue&.deliver_at || Time.current, line.club.title ] }
    end
  end

  # Open clubs whose issue goes out today, in the member's zone: they get their own heading.
  def today
    @today ||= lines.select { |line| line.open && line.issue.deliver_at.to_date == Time.zone.today }
  end

  def later
    lines - today
  end

  def paused
    @paused ||= memberships.select(&:active?).reject { |member| member.club.active? }.sort_by { |member| member.club.title }
                           .map { |member| Line.new(club: member.club, member: member, issue: nil, open: false, left: nil, question: nil) }
  end

  def empty?
    memberships.empty?
  end

  private

  def memberships
    @memberships ||= @user.members.includes(:club).to_a
  end

  def active_lines
    clubs = memberships.select(&:active?).map(&:club).select(&:active?)
    open_issues = @user.open_issues.where(club_id: clubs.map(&:id)).index_by(&:club_id)
    next_issues = Issue.unsent.where(club_id: clubs.map(&:id)).where("deliver_at > ?", Time.current)
                       .order(:deliver_at).group_by(&:club_id).transform_values(&:first)
    by_club = memberships.index_by(&:club_id)
    sat_out = IssueSkip.for_user(@user).where(issue_id: open_issues.values.map(&:id)).pluck(:issue_id)
    clubs.map do |club|
      member = by_club[club.id]
      if (issue = open_issues[club.id])
        Line.new(club: club, member: member, issue: issue, open: true, left: @up_next.left_in(issue),
                 question: @up_next.first_in(issue), sat_out: issue.id.in?(sat_out))
      else
        Line.new(club: club, member: member, issue: next_issues[club.id], open: false, left: nil, question: nil)
      end
    end
  end
end
