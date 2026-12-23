# Decides, for one user, whether now is a good moment for an answer nudge, and which one
# question it asks. NudgePlannerJob runs it every hour for everyone with nudges on.
# Nothing is queued in advance: each run looks at the member as they are now.
#
# The question comes from Up next (UpNext), so the usual rules hold. The planner then
# prefers a question on its last day, then one it hasn't asked yet, then another club
# than last time. It nudges only in waking hours, in the hours this member tends to
# answer (learned from their answers and taps), never while they're busy answering, and
# with a gap that shrinks near the deadline and grows when nudges get ignored.
# See docs/plans/2026-12-13-1900-feat-paced-nudges-plan.md.
class NudgePlanner
  WAKING_HOURS = 8..20 # a nudge may go out from 8:00 to 20:59, member time
  DEFAULT_HOURS = [ 9, 12, 19 ].freeze
  GOOD_HOURS = 3
  LEARN_FROM = 60.days
  MIN_SIGNALS = 5
  BUSY = 2.hours
  SETTLE = 1.day
  LAST_DAY = 1.day
  MAX_PER_QUESTION = 2
  MAX_GAP = 3.days
  LAST_DAY_MAX_GAP = 8.hours

  attr_reader :user, :now

  def initialize(user, now: Time.current)
    @user = user
    @now = now
  end

  # Sends a nudge and returns it, or returns nil when now isn't the moment.
  def run!
    return unless PushSubscription.enabled? && user.push_subscriptions.exists?
    return unless (card = choice)

    nudge = Nudge.create!(user: user, member: card.member, issue_question: card.question, sent_at: now)
    PushNotification.answer_nudge(nudge, last_day: last_day?(card)).deliver_later
    nudge
  end

  def choice
    return if busy?

    ready = candidates.select { |card| ready?(card) }
    last_club_id = last_nudge&.member&.club_id
    ready.each_with_index.min_by do |card, index|
      [ last_day?(card) ? 0 : 1, times_nudged(card), card.issue.club_id == last_club_id ? 1 : 0, index ]
    end&.first
  end

  # Up next's questions that may be nudged at all. One answer is enough: an issue the
  # member has written in gets no more nudges, though home still offers the rest.
  def candidates
    UpNext.new(user).cards.select do |card|
      next false if declined_ids.include?(card.question.id) || club_of_one?(card)
      next false unless awaiting_ids.include?(card.issue.id)

      count = times_nudged(card)
      next false if count >= MAX_PER_QUESTION
      next false if count.positive? && !last_day?(card)

      last_day?(card) || card.issue.open_at <= now - SETTLE
    end
  end

  # The local hours this member tends to respond: the busiest few over the last 60 days
  # of saved answers and opened nudges, within waking hours.
  def good_hours(zone)
    hours = response_times.map { |time| time.in_time_zone(zone).hour }.select { |hour| WAKING_HOURS.cover?(hour) }
    return DEFAULT_HOURS if hours.size < MIN_SIGNALS

    hours.tally.sort_by { |hour, count| [ -count, hour ] }.first(GOOD_HOURS).map(&:first)
  end

  private

  def club_of_one?(card)
    (@clubs_of_one ||= {}).fetch(card.issue.club_id) { |id| @clubs_of_one[id] = card.issue.club.alone? }
  end

  def ready?(card)
    zone = ActiveSupport::TimeZone[card.member.time_zone] || Time.zone
    hour = now.in_time_zone(zone).hour
    return false unless WAKING_HOURS.cover?(hour)
    return false unless last_day?(card) || good_hours(zone).include?(hour)

    last_nudge.nil? || last_nudge.sent_at <= now - gap(card)
  end

  def gap(card)
    left = card.issue.deliver_at - now
    base = if left > 3.days then 24.hours elsif left > LAST_DAY then 12.hours else 4.hours end
    [ base * (2**ignored_streak), last_day?(card) ? LAST_DAY_MAX_GAP : MAX_GAP ].min
  end

  def last_day?(card)
    card.issue.deliver_at - now <= LAST_DAY
  end

  # Nudges in a row, newest first, that the member let slide.
  def ignored_streak
    @ignored_streak ||= user.nudges.recent_first.limit(3).to_a.take_while { |nudge| nudge.ignored?(now) }.size
  end

  def busy?
    Answer.where(member_id: member_ids, updated_at: (now - BUSY)..).exists?
  end

  def last_nudge
    return @last_nudge if defined?(@last_nudge)

    @last_nudge = user.nudges.recent_first.includes(:member).first
  end

  def times_nudged(card)
    @nudge_counts ||= user.nudges.group(:issue_question_id).count
    @nudge_counts.fetch(card.question.id, 0)
  end

  def declined_ids
    @declined_ids ||= user.nudges.where.not(declined_at: nil).pluck(:issue_question_id).to_set
  end

  def awaiting_ids
    @awaiting_ids ||= user.issues_awaiting_answer.pluck(:id).to_set
  end

  def member_ids
    @member_ids ||= user.members.pluck(:id)
  end

  # One signal per save: the answer form saves a row for every question at once.
  def response_times
    @response_times ||= begin
      since = now - LEARN_FROM
      saves = Answer.where(member_id: member_ids, updated_at: since..).pluck(:updated_at).uniq { |time| time.to_i / 600 }
      taps = user.nudges.where(opened_at: since..).pluck(:opened_at)
      saves + taps
    end
  end
end
