# The newest newsletters across a member's clubs, for "Just out": a shelf of covers on home,
# under Up next, and on the club page. Up next is what to do now; this is what just landed.
# It reads each club's past through Scrapbook, so only sent issues with real answers count
# (an empty one never went out as a newsletter), and only members and answers the viewer
# may see.
#
# On home, the newest is always first, however old; other clubs' latest issues join it when
# they went out in the last week, one per club. With club, it's that club's latest few.
class JustOut
  RECENT = 7.days
  MAX_COVERS = 4
  CLUB_COVERS = 3

  Summary = Data.define(:answers, :names, :photos, :stack, :photo_count, :glimpse)

  attr_reader :club

  def initialize(user, club: nil)
    @user = user
    @club = club
  end

  # The issues on the shelf, newest first.
  def covers
    @covers ||= if club
      scrapbook = scrapbooks[club.id]
      scrapbook ? scrapbook.answered_issues.includes(:club).first(CLUB_COVERS) : []
    else
      latest, *others = latest_per_club
      [ latest, *others.select { |issue| issue.sent_at > RECENT.ago } ].compact.first(MAX_COVERS)
    end
  end

  def latest
    covers.first
  end

  def any?
    covers.any?
  end

  # How many real answers the issue had, the first names of who wrote them, one written
  # answer to quote (Scrapbook#glimpses) and a few of its photos, everyone's first before
  # anyone's second (Scrapbook#cover_collages), picked fresh on each visit.
  def summary(issue)
    scrapbook = scrapbooks.fetch(issue.club_id)
    answers = scrapbook.answers.where(issue_questions: { issue_id: issue.id })
    names = Member.where(id: answers.select(:member_id)).order(:id).map(&:first_name)
    photos = scrapbook.cover_collages.fetch(issue.id, [])
    Summary.new(answers: answers.count, names: names, photos: photos, stack: scrapbook.cover_stacks.fetch(issue.id, []),
                photo_count: scrapbook.photo_counts[issue.id].to_i, glimpse: scrapbook.glimpses[issue.id])
  end

  private

  def latest_per_club
    scrapbooks.values
              .filter_map { |scrapbook| scrapbook.answered_issues.includes(:club).first }
              .sort_by { |issue| [ issue.sent_at, issue.id ] }.reverse
  end

  def scrapbooks
    @scrapbooks ||= begin
      memberships = @user.members.active.includes(:club)
      memberships = memberships.where(club: club) if club
      memberships.to_h { |member| [ member.club_id, Scrapbook.new(member.club, member) ] }
    end
  end
end
