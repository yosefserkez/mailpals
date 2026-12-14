# The time-zone Stimulus controller sends the browser's zone here for a user who has
# none yet, so reminder emails give times they recognize.
class TimeZonesController < ApplicationController
  throttle only: :update, to: 20, within: 1.hour, per: :user

  def update
    authorize! current_user, to: :update?, with: TimeZonePolicy
    current_user.adopt_browser_timezone(params[:time_zone])
    head :no_content
  end
end
