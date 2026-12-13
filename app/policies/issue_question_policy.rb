# Answering one question from home (Up next). Only an active member, in an active club,
# while the issue is open, and announcements only for club admins.
class IssueQuestionPolicy < ApplicationPolicy
  def answer?
    issue = record.issue
    member = issue.club.active_membership(user)
    return false unless member && issue.club.active? && issue.in_progress?

    member.can_manage? || !record.section.to_sym.in?(Club.admin_only_sections)
  end
end
