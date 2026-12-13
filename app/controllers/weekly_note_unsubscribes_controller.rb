# Turns the Sunday note (WeeklyNote) off or back on, from its footer link. No sign-in:
# the signed token names the user. The page asks first (a GET never changes state); the
# POST also serves RFC 8058 one-click unsubscribe, which mail apps send without a CSRF token.
class WeeklyNoteUnsubscribesController < ApplicationController
  skip_before_action :authenticate
  skip_forgery_protection only: :create
  before_action :set_user

  def show
  end

  def create
    @user.update!(weekly_note_opted_out_at: Time.current) unless @user.weekly_note_opted_out?
    redirect_to weekly_note_unsubscribe_path(params[:token]), status: :see_other
  end

  def destroy
    @user.update!(weekly_note_opted_out_at: nil)
    redirect_to weekly_note_unsubscribe_path(params[:token]), status: :see_other
  end

  private

  def set_user
    @user = User.find_by_token_for(:weekly_note_unsubscribe, params[:token])
    return render "marketing_unsubscribes/invalid", status: :not_found unless @user

    authorize! @user, to: :manage_weekly_note?, context: { user: @user }
  end
end
