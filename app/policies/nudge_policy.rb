# Turning down a nudge: only the member it was sent to, while they're still in the club.
class NudgePolicy < ApplicationPolicy
  def decline?
    record.user_id == user.id && record.member.active? && record.declined_at.nil?
  end
end
