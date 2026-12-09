# A link in a reminder or issue email that opens one member's answer form for one issue,
# with no sign-in. The token signs [member id, issue id]. It has no timer: every request
# checks live state instead, so the link dies when the issue goes out, the member leaves,
# or the club pauses (a pause deletes unsent issues).
class AnswerLink
  attr_reader :member, :issue, :reason

  def self.token_for(member, issue)
    verifier.generate([ member.id, issue.id ], purpose: :answer_link)
  end

  def self.resolve(token)
    member_id, issue_id = verifier.verified(token.to_s, purpose: :answer_link)
    return new(reason: :invalid) unless member_id && issue_id

    member = Member.find_by(id: member_id)
    return new(reason: :member_gone) unless member&.active?

    issue = member.club.issues.find_by(id: issue_id)
    return new(member: member, reason: :issue_gone) unless issue
    return new(member: member, issue: issue, reason: :club_paused) unless member.club.active?
    return new(member: member, issue: issue, reason: :sent) if issue.sent?

    new(member: member, issue: issue)
  end

  def self.verifier
    @verifier ||= ActiveSupport::MessageVerifier.new(
      Rails.application.key_generator.generate_key("answer_link"),
      digest: "SHA256", serializer: JSON, url_safe: true
    )
  end

  def initialize(member: nil, issue: nil, reason: nil)
    @member = member
    @issue = issue
    @reason = reason
  end

  def valid?
    reason.nil?
  end
end
