# Throwaway inbox services, turned away at sign-up: a club is for people you know, and
# these addresses are how scripts make accounts in bulk. The list is short on purpose
# (config/disposable_email_domains.txt): add a domain when we see one used.
module DisposableEmail
  def self.domains
    @domains ||= Rails.root.join("config/disposable_email_domains.txt").readlines(chomp: true)
                      .map(&:strip).reject { |line| line.empty? || line.start_with?("#") }.to_set.freeze
  end

  # Matches the domain and any subdomain of it.
  def self.match?(email)
    domain = email.to_s.strip.downcase.split("@", 2).last.to_s
    parts = domain.split(".")
    (0...[ parts.size - 1, 0 ].max).any? { |i| domains.include?(parts[i..].join(".")) }
  end
end
