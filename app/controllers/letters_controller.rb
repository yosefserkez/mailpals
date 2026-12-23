# "Write a group letter": a club that runs once, for one person (GroupLetter). Same guards
# as a new club (ClubsController#create).
class LettersController < ApplicationController
  include ClubAllowance

  layout "club"
  skip_before_action :authenticate, only: :new
  before_action :sign_up_first, only: :new
  before_action :require_verified_email

  throttle only: :create, to: 5, within: 1.hour, per: :user
  throttle only: :create, to: 10, within: 1.hour, per: :ip
  guard_form only: :create
  before_action :check_club_allowance

  # GET /letters/new
  def new
    @letter = GroupLetter.new(owner: current_user)
  end

  # POST /letters
  def create
    @letter = GroupLetter.new(owner: current_user, **letter_params)
    if @letter.save
      redirect_to club_members_path(@letter.club, invite: 1, anchor: "invite"),
                  notice: "Your letter is open. Invite the people who should write in it."
    else
      render :new, status: :unprocessable_entity
    end
  end

  private

  # The public page (/group-letter) links here, so a visitor is most likely new. After
  # they sign up and confirm their email they come back to this form.
  def sign_up_first
    return if set_session

    session[:redirect_path] = new_letter_path
    redirect_to sign_up_path
  end

  def letter_params
    params.require(:group_letter).permit(:honoree_name, :honoree_email, :occasion, :goes_out_on, :timezone).to_h.symbolize_keys
  end
end
