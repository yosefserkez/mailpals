# The Sunday note: one email a week across all of a member's clubs. What goes out this
# week, what's still open after that, and the newsletters that went out last week.
#
# It goes out Sunday at 18:00 in the member's zone, at most once in 6 days, and only
# when an open issue still waits for a real answer. It stands in for the earlier
# reminders (Issue#send_reminder_emails keeps just the last-day one for these members).
# An issue the member sits out (IssueSkip) isn't in it until it has gone out.
class WeeklyNote
  SEND_DAY = 0 # Sunday
  SEND_HOUR = 18
  WEEK = 7.days
  ONCE_IN = 6.days

  Entry = Data.define(:member, :issue, :left, :answered, :opens_later)

  attr_reader :user, :now

  def initialize(user, now: Time.current)
    @user = user
    @now = now
  end

  def due?
    return false if user.weekly_note_opted_out?
    return false if user.weekly_note_sent_at && user.weekly_note_sent_at > now - ONCE_IN

    local = now.in_time_zone(zone)
    local.wday == SEND_DAY && local.hour == SEND_HOUR && worth_sending?
  end

  # Something still waits for a real answer.
  def worth_sending?
    (this_week + still_open).any? { |entry| !entry.answered && !entry.opens_later }
  end

  # Issues going out in the next 7 days, open or not.
  def this_week
    @this_week ||= entries.select { |entry| entry.issue.deliver_at <= now + WEEK }
  end

  # Open issues going out after this week that still wait for an answer.
  def still_open
    @still_open ||= entries.select { |entry| entry.issue.deliver_at > now + WEEK && !entry.answered && !entry.opens_later }
  end

  # Newsletters that went out in the last 7 days. An empty issue wasn't a newsletter.
  def last_week
    @last_week ||= Issue.where(club_id: members.keys, sent_at: (now - WEEK)..now)
                        .includes(:club).order(:sent_at)
                        .reject(&:empty?)
                        .map { |issue| Entry.new(member: members[issue.club_id], issue: issue, left: 0, answered: false, opens_later: false) }
  end

  # The soonest issue that still waits, for the main button.
  def first_waiting
    (this_week + still_open).find { |entry| !entry.answered && !entry.opens_later }
  end

  # The user's own zone, else their first active club's (see Member#time_zone).
  def zone
    members.values.min_by(&:id)&.time_zone || user.timezone
  end

  private

  # Active memberships in active clubs with someone else in them, by club id.
  def members
    @members ||= user.members.active.joins(:club).merge(Club.active.with_company).includes(:club, :user).index_by(&:club_id)
  end

  def entries
    @entries ||= begin
      issues = Issue.unsent.where(club_id: members.keys).where("issues.deliver_at > ?", now)
                    .where.not(id: IssueSkip.for_user(user).select(:issue_id))
                    .includes(:club).order(:deliver_at, :id).to_a
      waiting = user.issues_awaiting_answer.pluck(:id).to_set
      left = UpNext.new(user).cards.group_by { |card| card.issue.id }.transform_values(&:size)

      issues.map do |issue|
        opens_later = issue.open_at > now
        Entry.new(member: members[issue.club_id], issue: issue, left: left.fetch(issue.id, 0),
                  answered: !opens_later && !waiting.include?(issue.id), opens_later: opens_later)
      end
    end
  end
end
