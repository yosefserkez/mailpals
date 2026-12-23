# FormGuard refuses posts to sign-up, new club and invite that come back too fast or
# without the form's signed timestamp. A person fills the form in; a test posts at once.
# So integration tests posting to those forms get a timestamp from a little while ago,
# unless they pass form_started (or favorite_color) themselves: form_guard_test.rb does.
module FormGuardTestHelper
  GUARDED = [ %r{\A/sign_up\z}, %r{\A/clubs\z}, %r{\A/letters\z}, %r{\A/clubs/[^/]+/members\z}, %r{\A/join/[^/]+/request\z} ].freeze

  def post(path, **args)
    if GUARDED.any? { |pattern| pattern.match?(path.to_s.split("?").first) }
      params = (args[:params] || {}).to_h.with_indifferent_access
      unless params.key?(FormGuard::STARTED) || params.key?(FormGuard::HONEYPOT)
        args[:params] = params.merge(FormGuard::STARTED => FormGuard.token(1.minute.ago))
      end
    end
    super
  end
end
