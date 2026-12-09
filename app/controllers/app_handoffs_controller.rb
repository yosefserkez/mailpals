# The two ends of AppHandoff: Safari records where the app should open, and the
# installed app claims it when it opens or comes back to the front.
class AppHandoffsController < ApplicationController
  # Safari may not be signed in: the app keeps its own cookies on iOS. The handoff
  # token from the email link says who the member is.
  skip_before_action :authenticate
  throttle only: :create, to: 30, within: 10.minutes, per: :ip

  def create
    user = User.find_by_token_for(:app_handoff, params[:token].to_s)
    if user && AppHandoff.record(user, params[:path])
      head :no_content
    else
      head :unprocessable_entity
    end
  end

  # Answers 401 instead of the sign-in redirect, which would save this POST-only path
  # as the page to return to after sign in.
  def claim
    return head :unauthorized unless set_session

    authorize! current_user, to: :claim?, with: AppHandoffPolicy
    current_user.opened_app!
    render json: { path: AppHandoff.claim(current_user) }
  end
end
