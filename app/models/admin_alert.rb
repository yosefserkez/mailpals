# Tells the platform admins (ADMIN_EMAILS) that something needs a look: an email
# (AdminMailer#alert) and a push to each admin's devices. The push still arrives when
# no mail provider will send. One alert per key per throttle window, so a stuck
# provider doesn't send one per email.
class AdminAlert
  include Rails.application.routes.url_helpers

  def self.notify(key, subject:, body:, url: nil, throttle: 6.hours)
    new.notify(key, subject: subject, body: body, url: url, throttle: throttle)
  end

  def notify(key, subject:, body:, url:, throttle:)
    return false unless Rails.cache.write("admin_alert:#{key}", true, expires_in: throttle, unless_exist: true)

    Rails.logger.warn("[alert] #{subject}: #{body}")
    url ||= admin_system_url
    AdminMailer.alert(subject: subject, body: body, url: url).deliver_later
    admins.find_each do |admin|
      PushNotification.admin_alert(admin, title: "MailPals", body: subject, url: url).deliver_later
    end
    true
  end

  def default_url_options
    Rails.application.config.action_mailer.default_url_options || {}
  end

  private

  def admins
    User.where("lower(email) IN (?)", User.admin_emails.presence || [ "" ])
  end
end
