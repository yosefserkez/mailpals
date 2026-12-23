# Everyone can start ClubLimits::STARTER clubs, group letters included; a proven club earns
# more. At the limit, starting one explains how to get more instead of showing the form.
module ClubAllowance
  private

  def check_club_allowance
    return if current_user.can_create_club?

    @club_allowance = ClubLimits.allowance(current_user)
    render "clubs/limit", status: (action_name == "create" ? :unprocessable_entity : :ok)
  end
end
