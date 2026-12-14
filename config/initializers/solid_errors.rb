# Solid Errors records every error Rails reports (Rails.error: unhandled request and job
# errors, and Rails.error.report) in the primary database. Admins see them at
# /admin/errors and get an email when an error is new or comes back after being
# resolved, not on every repeat. Params and job arguments are never stored: they carry
# members' answers.
Rails.application.configure do
  config.solid_errors.send_emails = Rails.env.production?
  # The same list as User.admin_emails (no app classes in initializers).
  config.solid_errors.email_to = ENV.fetch("ADMIN_EMAILS", "").split(",").map(&:strip).compact_blank.join(",").presence
  config.solid_errors.email_from = "MailPals <mail@mail.mailpals.net>"
  config.solid_errors.email_every_occurrence = false
  config.solid_errors.email_subject_prefix = "[Mailpals]"
  # No emoji in subject lines (AGENTS.md).
  config.solid_errors.email_subject = lambda do |error:, occurrence:, reason:|
    subject = "#{error.severity}: #{error.exception_class}"
    reason == :reopened ? "#{subject} (back again)" : subject
  end
  config.solid_errors.destroy_after = 30.days
  config.solid_errors.record_params = false
  config.solid_errors.record_arguments = false
end
