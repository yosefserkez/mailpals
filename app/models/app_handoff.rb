# Moves a member from Safari to the installed app on iOS, where a tapped link can't
# open the app. An email link carries the member's handoff token. When it opens in
# Safari, the page records "this member wants this page" for a few minutes. When the
# member opens the app from the home screen, the app claims it and goes there.
class AppHandoff
  TTL = 15.minutes
  MAX_PATH = 2_000

  def self.record(user, path)
    return false unless internal_path?(path)

    Rails.cache.write(key(user), path, expires_in: TTL)
    true
  end

  # Returns the waiting path once, then forgets it.
  def self.claim(user)
    path = Rails.cache.read(key(user))
    Rails.cache.delete(key(user)) if path
    path
  end

  # Only paths on this site: "/clubs/1", never "//evil.com" or "https://...".
  def self.internal_path?(path)
    path.is_a?(String) && path.length <= MAX_PATH && path.start_with?("/") && !path.start_with?("//") &&
      !path.include?("\\") && URI.parse(path).host.nil?
  rescue URI::InvalidURIError
    false
  end

  def self.key(user)
    "app_handoffs/#{user.id}"
  end
  private_class_method :key
end
