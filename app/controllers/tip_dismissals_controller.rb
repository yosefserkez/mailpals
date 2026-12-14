# "Got it" on a tip card. The tip stays hidden on every device and lives on in Helpful
# bits at the end of home.
class TipDismissalsController < ApplicationController
  def create
    raise ActiveRecord::RecordNotFound unless params[:tip].in?(User::TIPS)

    authorize! current_user, to: :dismiss_tip?
    current_user.dismiss_tip!(params[:tip])
    respond_to do |format|
      format.turbo_stream { render turbo_stream: turbo_stream.remove("tip") }
      format.html { redirect_to clubs_path }
    end
  end
end
