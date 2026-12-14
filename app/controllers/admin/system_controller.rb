class Admin::SystemController < AdminController
  def show
    @info = {
      "Rails env" => Rails.env,
      "Rails version" => Rails.version,
      "Ruby version" => RUBY_VERSION,
      "App revision" => app_revision,
      "Admins configured" => User.admin_emails.size,
      "Resend configured" => resend_configured? ? "yes" : "no",
      "Errors (unresolved)" => unresolved_errors
    }
    @mail = mail_status
    @databases = database_sizes
    @queue = queue_counts
  end

  private

  def app_revision
    ENV["KAMAL_VERSION"].presence ||
      (File.read(Rails.root.join("REVISION")).strip if File.exist?(Rails.root.join("REVISION"))) ||
      "unknown"
  end

  def resend_configured?
    Resend.api_key.present? && Resend.api_key != "dummy_key_for_non_production"
  end

  def unresolved_errors
    SolidErrors::Error.where(resolved_at: nil).count
  rescue ActiveRecord::ActiveRecordError
    "-"
  end

  # Each provider in MAIL_PROVIDERS order: emails sent today (UTC), refusals today by
  # kind (MailProviders::Monitor) and when a spent quota resets.
  def mail_status
    today = Time.current.utc.all_day
    sent = SentEmail.where(created_at: today).group(:provider).count
    sent["resend"] = sent.delete(nil).to_i + sent["resend"].to_i if sent.key?(nil)
    counts = MailProviders::Monitor.counts
    rows = MailProviders.names.map do |name|
      { name: name, sent: sent[name].to_i, counts: counts[name], spent_until: MailProviders::Spent.until(name) }
    end
    { rows: rows, all_refused: counts.dig("all", :refused) }
  end

  def database_sizes
    ActiveRecord::Base.configurations.configs_for(env_name: Rails.env).filter_map do |config|
      path = config.database
      next unless path && File.exist?(path)
      [ config.name, File.size(path) ]
    end
  end

  def queue_counts
    {
      "Ready" => SolidQueue::ReadyExecution.count,
      "Scheduled" => SolidQueue::ScheduledExecution.count,
      "Failed" => SolidQueue::FailedExecution.count
    }
  rescue ActiveRecord::ActiveRecordError, NameError
    {}
  end
end
