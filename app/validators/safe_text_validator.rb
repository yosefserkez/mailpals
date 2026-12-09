# Rejects text that could turn an email we send into spam or phishing: links, bare
# domains, email addresses and phone numbers. Use it on any user text that ends up in
# an email subject or body (club titles, issue titles, names).
#
#   validates :title, safe_text: true
class SafeTextValidator < ActiveModel::EachValidator
  COMMON_TLDS = %w[
    com net org io co me info biz xyz app dev ai ly us uk ca de fr ru cn in br au
    top site online shop store link click live help support today world life tk
    ml ga cf gq gl gd to cc ws page sh so st tv vip win bid men club
  ].freeze

  PATTERNS = [
    %r{\b[a-z][a-z0-9+.-]*://}i,                          # http://, https://, ftp://
    /\bwww\d?\./i,                                        # www.example
    %r{\b[a-z0-9-]+(?:\.[a-z0-9-]+)*\.[a-z]{2,}/}i,       # example.anything/path
    /\b[a-z0-9-]+\.(?:#{COMMON_TLDS.join("|")})\b/i,      # example.com
    /[^\s@]+@[^\s@]+\.[^\s@]+/,                           # name@example.com
    /(?<!\d)\(?\d{3}\)?[\s.-]?\d{3}[\s.-]?\d{4}(?!\d)/,   # (555) 123-4567
    /\+\d[\d\s().-]{6,}\d/                                # +44 20 7946 0958
  ].freeze

  def self.unsafe?(value)
    value.present? && PATTERNS.any? { |pattern| pattern.match?(value.to_s) }
  end

  def validate_each(record, attribute, value)
    return unless self.class.unsafe?(value)

    record.errors.add(attribute, options[:message] || "can't contain links, email addresses or phone numbers")
  end
end
