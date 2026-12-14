# A member sees and changes only their own account.
class UserPolicy < ApplicationPolicy
  def show?
    record == user
  end

  def dismiss_tip?
    record == user
  end

  def update_preferences?
    record == user
  end

  # From the Sunday note's footer, without sign-in: the token names the user.
  def manage_weekly_note?
    record == user
  end
end
