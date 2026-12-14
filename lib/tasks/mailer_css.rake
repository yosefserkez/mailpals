# Emails get their own small stylesheet (config/tailwind.mailer.config.js explains why).
# It builds with the site's CSS, so assets:precompile, test:prepare and bin/dev all have it.
namespace :tailwindcss do
  def mailer_css_command
    [
      Tailwindcss::Ruby.executable,
      "-i", Rails.root.join("lib/assets/mailer/mailer.tailwind.css").to_s,
      "-o", Rails.root.join("lib/assets/builds/mailer.css").to_s,
      "-c", Rails.root.join("config/tailwind.mailer.config.js").to_s
    ]
  end

  desc "Build the email stylesheet"
  task build_mailer: :environment do
    system(Tailwindcss::Commands::ENV, *mailer_css_command, "--minify", exception: true)
  end

  desc "Watch and build the email stylesheet"
  task watch_mailer: :environment do
    system(Tailwindcss::Commands::ENV, *mailer_css_command, "-w")
  rescue Interrupt
    nil
  end
end

Rake::Task["tailwindcss:build"].enhance([ "tailwindcss:build_mailer" ]) if Rake::Task.task_defined?("tailwindcss:build")
