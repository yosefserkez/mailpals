# Spaces out a member's reminder emails when several of their clubs would remind them
# at about the same time. Reminders keep their schedule and their count. When another
# open issue still waiting for this member has a reminder within WINDOW of this one, the
# reminders go SPACING apart, soonest issue first. The mailer skips a reminder whose
# member answered in the meantime, so a late one never nags someone who's done.
class ReminderStagger
  WINDOW = 3.hours
  SPACING = 3.hours

  # How long to hold this member's reminder for this issue, or nil to send it now.
  # due is when the reminder was scheduled for.
  def self.wait_for(member, issue, due:)
    others = member.user.issues_awaiting_answer.where.not(id: issue.id).to_a
    together = others.select { |other| other.reminder_times.any? { |time| (time - due).abs < WINDOW } }
    ahead = together.count { |other| ([ other.deliver_at, other.id ] <=> [ issue.deliver_at, issue.id ]).negative? }
    return if ahead.zero?

    [ ahead * SPACING, (issue.deliver_at - Time.current) / 2 ].min.then { |wait| wait.positive? ? wait : nil }
  end
end
