# A member sees and changes only their own account.
class UserPolicy < ApplicationPolicy
  def show?
    record == user
  end

  def dismiss_tip?
    record == user
  end
end
