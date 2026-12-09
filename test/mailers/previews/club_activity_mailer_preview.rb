# Preview all emails at http://localhost:3000/rails/mailers/club_activity_mailer
class ClubActivityMailerPreview < ActionMailer::Preview
  def crickets
    issue = sample_issue
    ClubActivityMailer.quiet_issue(owner_of(issue.club), issue, issue.club.issues.unsent.first, 2)
  end

  def last_call
    issue = sample_issue
    ClubActivityMailer.quiet_issue(owner_of(issue.club), issue, issue.club.issues.unsent.first, 1)
  end

  def napping
    club = Club.inactive.find_by(paused_reason: "inactivity") || sample_issue.club
    member = owner_of(club)
    member.club.paused_reason = "inactivity"
    member.club.active = false
    ClubActivityMailer.napping(member)
  end

  def woken
    club = sample_issue.club
    ClubActivityMailer.woken(owner_of(club), club.members.active.last)
  end

  private

  def sample_issue
    Issue.joins(:club).merge(Club.active).order(:id).last || raise("Create a club with issues to preview these emails")
  end

  def owner_of(club)
    club.members.active.find_by(role: :owner) || club.members.active.first
  end
end
