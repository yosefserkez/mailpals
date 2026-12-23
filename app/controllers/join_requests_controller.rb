# Joining from an invite link without an account: a name and an email address, then one
# email whose link sets a password and joins (Identity::PasswordResetsController). Nobody
# is in the club until they've opened it. The page says the same thing for every address,
# so it can't be used to find out who has an account.
class JoinRequestsController < ApplicationController
  layout "application"
  skip_before_action :authenticate
  before_action :set_club

  throttle only: :create, to: 10, within: 1.hour, per: :ip
  guard_form only: :create

  def create
    @join_request = JoinRequest.new(club: @club, name: params[:name], email: params[:email],
                                    signup_source: SignupSource.load(session[:came_from]))
    if @join_request.save
      render :create
    else
      flash.now[:alert] = @join_request.error
      render :new, status: :unprocessable_entity
    end
  end

  private

  def set_club
    @club = Club.find_by!(invite_code: params[:invite_code])
  end
end
