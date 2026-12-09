# Platform totals and daily series for the admin overview.
class Admin::Metrics
  WINDOWS = [ 30, 90, 365 ].freeze

  attr_reader :window

  def initialize(window: 30, now: Time.current)
    @window = WINDOWS.include?(window.to_i) ? window.to_i : 30
    @now = now
  end

  def totals
    {
      users: stat(User),
      clubs: stat(Club),
      issues_sent: stat(Issue.where.not(sent_at: nil), column: :sent_at),
      answers: stat(Answer),
      comments: stat(Comment),
      emails_sent: stat(SentEmail)
    }
  end

  def club_counts
    { active: Club.where(active: true).count, paused: Club.where(active: [ false, nil ]).count }
  end

  def series
    {
      "Signups" => daily(User),
      "Issues sent" => daily(Issue.where.not(sent_at: nil), column: :sent_at),
      "Answers" => daily(Answer),
      "Comments" => daily(Comment),
      "Emails sent" => daily(SentEmail)
    }
  end

  def failed_jobs
    SolidQueue::FailedExecution.count
  rescue ActiveRecord::ActiveRecordError, NameError
    nil
  end

  # Zero-filled [[date, count], ...] for the last `window` days, oldest first.
  def daily(scope, column: :created_at)
    start = (@now.to_date - (window - 1))
    table = scope.arel_table.name
    counts = scope.where(column => start.beginning_of_day..@now.end_of_day)
                  .group(Arel.sql("date(#{table}.#{column})"))
                  .count
                  .transform_keys(&:to_s)
    (start..@now.to_date).map { |day| [ day, counts.fetch(day.to_s, 0) ] }
  end

  private

  def stat(scope, column: :created_at)
    {
      total: scope.count,
      last_7: scope.where(column => 7.days.ago(@now)..@now).count,
      last_30: scope.where(column => 30.days.ago(@now)..@now).count
    }
  end
end
