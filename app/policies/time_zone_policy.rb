# A user sets only their own time zone.
class TimeZonePolicy < ApplicationPolicy
  def update?
    record == user
  end
end
