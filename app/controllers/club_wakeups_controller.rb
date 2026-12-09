# One-click wake-up for a club that paused itself from inactivity. The link lives in the
# nap email, so it works signed out. GET only shows a button: mail scanners open links,
# and a GET that woke the club would wake clubs at random.
class ClubWakeupsController < ApplicationController
  skip_before_action :authenticate
  before_action :set_member

  def show
  end

  def create
    @club.update!(active: true)
    @club.members.active.select(&:can_manage?).each do |manager|
      ClubActivityMailer.woken(manager, @member).deliver_later
    end
    redirect_to root_path, notice: "☀️ #{@club.title} is awake! A new issue is open."
  end

  private

  def set_member
    @member = Member.find_by_token_for(:club_wake, params[:token])
    @club = @member&.club
    return if @member&.active? && @club.paused_for_inactivity?

    render :unavailable, status: :unprocessable_entity
  end
end
