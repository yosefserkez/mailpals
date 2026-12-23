# Aggregate counts for the public landing page. Counts only, never names or anything
# that points at a club or a member.
#
# An active club is one a visitor would call alive: it isn't paused, it has at least two
# active members, and it sent a newsletter with at least one real answer in the last
# ACTIVE_WINDOW. That leaves out test clubs, solo clubs and abandoned ones. A group letter
# (clubs.one_off) isn't a club that's going, so it doesn't count as one until its owner
# keeps it going. What it sent and the answers in it are real, so those do count.
class LandingStats < Data.define(:active_clubs, :newsletters_sent, :answers_written)
  ACTIVE_WINDOW = 90.days
  CACHE_TTL = 5.minutes

  # A stat shows only once it is big enough to help, not to embarrass.
  FLOORS = { active_clubs: 10, newsletters_sent: 25, answers_written: 100 }.freeze

  def self.current
    Rails.cache.fetch("landing_stats/v1", expires_in: CACHE_TTL) { compute }
  end

  def self.compute
    new(active_clubs: active_club_count, newsletters_sent: newsletter_issues.count, answers_written: Answer.answered.count)
  end

  def self.active_club_count
    lively = Answer.answered.joins(issue_question: :issue)
      .where(issues: { sent_at: ACTIVE_WINDOW.ago.. })
      .select("issues.club_id")
    with_two_members = Member.active.group(:club_id).having("COUNT(*) >= 2").select(:club_id)

    Club.active.where(one_off: false).where(id: lively).where(id: with_two_members).count
  end

  # Issues that went out as a newsletter: sent, with at least one real answer.
  def self.newsletter_issues
    Issue.where.not(sent_at: nil)
      .where(id: Answer.answered.joins(:issue_question).select("issue_questions.issue_id"))
  end

  def visible
    to_h.select { |name, count| count >= FLOORS.fetch(name) }
  end
end
