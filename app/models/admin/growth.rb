# The numbers that say whether MailPals grows. Sign-ups and club counts mislead: many
# clubs hold one person who was only looking. So a club counts once a second person joins,
# and it's active while people write in it. A group letter (clubs.one_off) runs once, so it
# counts only as a letter until its owner keeps it going.
class Admin::Growth
  ACTIVE_WITHIN = 60.days # covers a club that goes out once a month
  PEOPLE = 2
  WEEKS = 12
  FROM_A_CLUB = "a member of another club"
  UNKNOWN = "unknown (before we counted)"

  def initialize(now: Time.current)
    @now = now
  end

  def active_clubs
    active_at(@now)
  end

  # Group letters that went out in the last WEEKS weeks with PEOPLE or more writers.
  def letters_sent
    lively_issues(one_off: true).count { |_, sent_at| sent_at >= weeks.first.beginning_of_day }
  end

  # [[week start, active clubs at the end of that week], ...], oldest first.
  def active_clubs_weekly
    weeks.map { |week| [ week, active_at([ week.end_of_week.end_of_day, @now ].min) ] }
  end

  # Clubs by the week their second person joined.
  def new_clubs_weekly
    counts = real_clubs.values.map { |at| at.to_date.beginning_of_week }.tally
    weeks.map { |week| [ week, counts.fetch(week, 0) ] }
  end

  # { source => clubs } for clubs whose second person joined in the last WEEKS weeks,
  # the biggest first. A club started by someone already in another club counts as that,
  # however they first signed up: it's the loop we want to see grow.
  def new_clubs_by_source
    recent = real_clubs.select { |_, at| at >= weeks.first.beginning_of_day }.keys
    owners = Member.owner.where(club_id: recent).includes(:user, :club).uniq(&:club_id)
    owners.map { |owner| source_of(owner) }.tally.sort_by { |source, count| [ -count, source ] }.to_h
  end

  # { source => sign-ups } over the same weeks.
  def signups_by_source
    User.where(created_at: weeks.first.beginning_of_day..).group(:signup_source).count
        .transform_keys { |source| source || UNKNOWN }.sort_by { |source, count| [ -count, source ] }.to_h
  end

  private

  def weeks
    @weeks ||= (0...WEEKS).map { |n| (@now.to_date - n.weeks).beginning_of_week }.reverse
  end

  def active_at(time)
    lively_issues.select { |_, sent_at| sent_at <= time && sent_at > time - ACTIVE_WITHIN }.map(&:first).uniq.size
  end

  # [[club id, sent at], ...] for issues that PEOPLE or more people really wrote in.
  def lively_issues(one_off: false)
    (@lively_issues ||= {})[one_off] ||= Answer.answered.joins(issue_question: { issue: :club })
                             .where(clubs: { one_off: one_off })
                             .where(issues: { sent_at: (weeks.first.beginning_of_day - ACTIVE_WITHIN)..@now })
                             .group("issues.id", "issues.club_id", "issues.sent_at")
                             .having("COUNT(DISTINCT answers.member_id) >= ?", PEOPLE)
                             .pluck("issues.club_id", "issues.sent_at")
  end

  # { club id => when its second person joined }
  def real_clubs
    @real_clubs ||= Member.active.joins(:club).where(clubs: { one_off: false }).order(:activated_at).pluck(:club_id, :activated_at)
                          .group_by(&:first).transform_values { |rows| rows.dig(PEOPLE - 1, 1) }.compact
  end

  def source_of(owner)
    elsewhere = owner.user.members.active.where.not(club_id: owner.club_id).where.not(role: :owner)
    return FROM_A_CLUB if elsewhere.exists?(activated_at: ..owner.club.created_at)

    owner.user.signup_source || UNKNOWN
  end
end
