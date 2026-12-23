# Pages opened from an email link with no sign-in. The token (AnswerLink) is the only
# credential: it names one member and one issue, and it's checked again on every request.
module AnswerLinkAccess
  extend ActiveSupport::Concern

  private

  def resolve_link
    link = AnswerLink.resolve(params[:token])
    @member = link.member
    @issue = link.issue
    @club = @member&.club
    return if link.valid?

    AnalyticsEvent.record("answer_link_dead", member: @member, issue: @issue)
    @reason = link.reason
    @issue = nil # the page names its issue only for a live link
    render "answer_links/unavailable", status: :unprocessable_entity
  end
end
