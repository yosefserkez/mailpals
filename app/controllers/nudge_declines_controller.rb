# "Not this one" on an answer nudge. The service worker POSTs here without opening the
# app, so there is no session and no CSRF token: the signed token is the key. It names
# one nudge and is void once used (Nudge#generate_token_for(:decline)). The question
# isn't nudged again; it still waits in Up next and on the answer form.
class NudgeDeclinesController < ApplicationController
  skip_before_action :authenticate
  skip_forgery_protection

  def create
    nudge = Nudge.find_by_token_for(:decline, params[:token])
    return head :not_found unless nudge

    authorize! nudge, to: :decline?, context: { user: nudge.user }
    nudge.decline!
    AnalyticsEvent.record("push_nudge_declined", member: nudge.member, issue: nudge.issue_question.issue)
    head :no_content
  end
end
