# The newest newsletters across a member's clubs, for "Just out" on home, under Up next.
# Up next is what to do now; this is what just landed. It reads each club's past through
# Scrapbook, so only sent issues with real answers count (an empty one never went out as a
# newsletter), and only members and answers the viewer may see.
#
# The newest one is always featured, however old. Other clubs' latest issues join it as
# short lines when they went out in the last week. With club, it's that club's latest
# only, for the top of the club page.
class JustOut
  RECENT = 7.days
  MAX_OTHERS = 3
  MAX_PHOTOS = 4

  Summary = Data.define(:answers, :names, :photos)

  attr_reader :club

  def initialize(user, club: nil)
    @user = user
    @club = club
  end

  def latest
    issues.first
  end

  def others
    issues.drop(1).select { |issue| issue.sent_at > RECENT.ago }.first(MAX_OTHERS)
  end

  def any?
    latest.present?
  end

  # How many real answers the issue had, the first names of who wrote them, and a few photos.
  def summary(issue)
    scrapbook = scrapbooks.fetch(issue.club_id)
    answers = scrapbook.answers.where(issue_questions: { issue_id: issue.id })
    names = Member.where(id: answers.select(:member_id)).order(:id).map(&:first_name)
    photos = scrapbook.photos.where("issues.id = ?", issue.id).limit(MAX_PHOTOS).to_a
    Summary.new(answers: answers.count, names: names, photos: photos)
  end

  private

  def issues
    @issues ||= scrapbooks.values
                          .filter_map { |scrapbook| scrapbook.answered_issues.includes(:club).first }
                          .sort_by { |issue| [ issue.sent_at, issue.id ] }.reverse
  end

  def scrapbooks
    @scrapbooks ||= begin
      memberships = @user.members.active.includes(:club)
      memberships = memberships.where(club: club) if club
      memberships.to_h { |member| [ member.club_id, Scrapbook.new(member.club, member) ] }
    end
  end
end
