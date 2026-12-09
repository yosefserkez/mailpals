# A member claims only their own handoff.
class AppHandoffPolicy < ApplicationPolicy
  def claim?
    record == user
  end
end
