class Admin::SystemController < AdminController
  def show
    @info = {
      "Rails env" => Rails.env,
      "Rails version" => Rails.version,
      "Ruby version" => RUBY_VERSION,
      "App revision" => app_revision,
      "Admins configured" => User.admin_emails.size,
      "Resend configured" => resend_configured? ? "yes" : "no"
    }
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
