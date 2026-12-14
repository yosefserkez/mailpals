# Small choices a member makes in place, like the photo layout toggle on an issue page.
# The page switches at once and saves here in the background; without JavaScript the
# toggle is a form and comes back to the same page.
class PreferencesController < ApplicationController
  def update
    layout = params[:photo_layout]
    raise ActionController::BadRequest, "unknown photo layout" unless layout.in?(User::PHOTO_LAYOUTS)

    authorize! current_user, to: :update_preferences?
    current_user.choose_photo_layout!(layout)
    respond_to do |format|
      format.json { head :no_content }
      format.html { redirect_back_or_to clubs_path }
    end
  end
end
