# Delivery, open, bounce and complaint rates for the admin overview, from
# Resend webhook events on sent_emails. Rates count only emails Resend has
# reported on, so rows from before the webhook don't drag them down.
class Admin::EmailStats
  attr_reader :window

  def initialize(window: 30, now: Time.current)
    @window = Admin::Metrics::WINDOWS.include?(window.to_i) ? window.to_i : 30
    @now = now
  end

  def summary
    row(scope)
  end

  # [[mailer, row], ...], busiest first.
  def by_mailer
    scope.group(:mailer).pluck(:mailer, *aggregates)
         .map { |mailer, *counts| [ mailer, build_row(counts) ] }
         .sort_by { |_, r| -r[:sent] }
  end

  def tracking_since
    SentEmail.tracked.minimum(:created_at)
  end

  private

  def scope
    SentEmail.where(created_at: (@now.to_date - (window - 1)).beginning_of_day..@now)
  end

  def aggregates
    table = SentEmail.arel_table
    [ Arel.star.count, table[:last_event].count ] +
      SentEmail::EVENT_COLUMNS.values.map { |column| table[column].count }
  end

  def row(relation)
    build_row(relation.pick(*aggregates))
  end

  def build_row(counts)
    sent, tracked, *events = counts
    row = { sent: sent, tracked: tracked }
    SentEmail::EVENT_COLUMNS.values.zip(events).each do |column, count|
      key = column.to_s.delete_suffix("_at").to_sym
      row[key] = count
      row[:"#{key}_rate"] = tracked.zero? ? nil : (100.0 * count / tracked).round(1)
    end
    row
  end
end
