class Admin::SentEmailsController < AdminController
  include Admin::Paginatable

  def index
    scope = filtered(SentEmail.all)
    @mailers = SentEmail.distinct.order(:mailer).pluck(:mailer)
    @counts_by_mailer = scope.group(:mailer).order(count_all: :desc).count
    @daily = Admin::Metrics.new(window: 30).daily(scope)
    @sent_emails = paginate(scope.recent.includes(:user))
  end

  def show
    @sent_email = SentEmail.find(params[:id])
  end

  def refresh_status
    sent_email = SentEmail.find(params[:id])
    if sent_email.message_id.blank? || sent_email.provider.present? && sent_email.provider != "resend"
      return redirect_to admin_sent_email_path(sent_email), alert: "This email has no Resend message ID."
    end

    response = Resend::Emails.get(sent_email.message_id)
    redirect_to admin_sent_email_path(sent_email), notice: "Resend status: #{response[:last_event].presence || 'unknown'}"
  rescue Resend::Error, HTTParty::Error, SocketError, Timeout::Error => e
    redirect_to admin_sent_email_path(sent_email), alert: "Could not fetch status from Resend: #{e.message}"
  end

  private

  def filtered(scope)
    scope = scope.where(mailer: params[:mailer]) if params[:mailer].present?
    if params[:recipient].present?
      pattern = "%#{SentEmail.sanitize_sql_like(params[:recipient].strip)}%"
      scope = scope.where(SentEmail.arel_table[:to].matches(pattern))
    end
    if (from = parse_date(params[:from]))
      scope = scope.where(created_at: from.beginning_of_day..)
    end
    if (to = parse_date(params[:to]))
      scope = scope.where(created_at: ..to.end_of_day)
    end
    scope
  end

  def parse_date(value)
    Date.iso8601(value) if value.present?
  rescue Date::Error
    nil
  end
end
