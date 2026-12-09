# How many members answer each issue, for the admin overview. Live queries, like
# Admin::Metrics: the volumes don't need snapshots.
#
# A real answer has words or a picture; the form also saves blank rows. An issue's
# members are those active by the time it went out.
class Admin::Engagement
  BASELINE_DAYS = 180
  THIN_CLUB_ISSUES = 6

  attr_reader :window

  def initialize(window: 30, now: Time.current)
    @window = Admin::Metrics::WINDOWS.include?(window.to_i) ? window.to_i : 30
    @now = now
  end

  def answer_rate_weekly
    weekly { |stats| rate(stats.select { |s| s[:answerers].positive? }) }
  end

  def empty_issues_weekly
    weekly { |stats| stats.count { |s| s[:answerers].zero? } }
  end

  def thin_share_weekly
    weekly { |stats| thin_share(stats) }
  end

  # Each member's first real answer to each issue sent in the window, against that issue's
  # own reminder schedule.
  def answer_timing
    counts = { before_reminder: 0, after_reminder: 0, last_24_hours: 0, after_delivery: 0 }
    issues = window_issues.index_by(&:id)
    first_answers(issues.keys).each do |(issue_id, _member_id), answered_at|
      counts[timing_bucket(issues[issue_id], answered_at)] += 1
    end
    counts
  end

  # { event name => [[week start, count], ...] } for the window.
  def link_events_weekly
    counts = AnalyticsEvent.where(created_at: window_range).pluck(:name, :created_at)
                           .map { |name, at| [ name, at.to_date.beginning_of_week ] }.tally
    AnalyticsEvent::NAMES.index_with do |name|
      weeks.map { |week| [ week, counts.fetch([ name, week ], 0) ] }
    end
  end

  # Active clubs whose last few sent issues averaged one or two answerers.
  def thin_clubs
    clubs = Club.active.to_a
    recent = Issue.sent.where(club_id: clubs.map(&:id)).group_by(&:club_id)
                  .transform_values { |issues| issues.first(THIN_CLUB_ISSUES) }
    stats = issue_stats(recent.values.flatten).group_by { |s| s[:club_id] }
    members = Member.active.where(club_id: recent.keys).group(:club_id).count

    clubs.filter_map do |club|
      club_stats = stats[club.id] or next
      average = club_stats.sum { |s| s[:answerers] }.fdiv(club_stats.size)
      next unless average.between?(1, 2)

      { club: club, members: members.fetch(club.id, 0), average: average.round(1), issues: club_stats.size }
    end
  end

  # The same answer rate and thin share for the 180 days before answer links launched
  # (the first link open), or before now when they haven't.
  def baseline
    finish = launched_at || @now
    stats = issue_stats(sent_issues((finish - BASELINE_DAYS.days)..finish))
    answered = stats.select { |s| s[:answerers].positive? }
    { answer_rate: rate(answered), thin_share: thin_share(stats), issues: answered.size, until: finish.to_date }
  end

  def launched_at
    return @launched_at if defined?(@launched_at)

    @launched_at = AnalyticsEvent.where(name: %w[answer_link_opened answer_link_saved]).minimum(:created_at)
  end

  private

  def window_range
    (@now.to_date - (window - 1)).beginning_of_day..@now
  end

  def weeks
    (window_range.begin.to_date..@now.to_date).map(&:beginning_of_week).uniq
  end

  def weekly
    by_week = window_stats.group_by { |s| s[:sent_at].to_date.beginning_of_week }
    weeks.map { |week| [ week, yield(by_week.fetch(week, [])) ] }
  end

  def window_issues
    @window_issues ||= sent_issues(window_range)
  end

  def window_stats
    @window_stats ||= issue_stats(window_issues)
  end

  def sent_issues(range)
    Issue.where(sent_at: range).to_a
  end

  def issue_stats(issues)
    return [] if issues.empty?

    answerers = real_answers(issues.map(&:id)).group("issue_questions.issue_id").distinct.count(:member_id)
    joined = Member.active.where(club_id: issues.map(&:club_id).uniq).pluck(:club_id, :activated_at).group_by(&:first)
    issues.map do |issue|
      members = joined.fetch(issue.club_id, []).count { |_, activated_at| activated_at <= issue.sent_at }
      { club_id: issue.club_id, sent_at: issue.sent_at, members: members, answerers: answerers.fetch(issue.id, 0) }
    end
  end

  def real_answers(issue_ids)
    Answer.joins(:issue_question)
          .where(issue_questions: { issue_id: issue_ids })
          .where(<<~SQL.squish)
            trim(coalesce(answers.content, '')) <> ''
            OR EXISTS (SELECT 1 FROM active_storage_attachments s
                       WHERE s.record_type = 'Answer' AND s.record_id = answers.id AND s.name = 'images')
          SQL
  end

  # { [issue_id, member_id] => first answer time }
  def first_answers(issue_ids)
    real_answers(issue_ids).group("issue_questions.issue_id", "answers.member_id").minimum("answers.created_at")
  end

  def timing_bucket(issue, answered_at)
    reminder_at = issue.first_reminder_at
    if answered_at > issue.deliver_at then :after_delivery
    elsif answered_at >= issue.deliver_at - 1.day then :last_24_hours
    elsif reminder_at && answered_at >= reminder_at then :after_reminder
    else :before_reminder
    end
  end

  def rate(stats)
    members = stats.sum { |s| s[:members] }
    members.zero? ? 0 : (100.0 * stats.sum { |s| s[:answerers] } / members).floor
  end

  def thin_share(stats)
    answered = stats.select { |s| s[:answerers].positive? }
    answered.empty? ? 0 : (100.0 * answered.count { |s| s[:answerers] <= 2 } / answered.size).floor
  end
end
