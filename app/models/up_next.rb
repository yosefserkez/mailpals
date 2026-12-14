# The questions a member still has to answer, across every open issue of their active
# clubs, one card at a time at the top of home. Soonest delivery first, then each issue's
# own question order (the answer form's). A question with a real answer (Answer.answered)
# is done. Announcements are only for club admins.
#
# Skips last for this visit only: they ride in the request (skip[]), never the database.
class UpNext
  Card = Data.define(:member, :issue, :question)
  MAX_SKIPS = 200

  attr_reader :user, :skipped

  # first: a question to show first, when it's in the queue (a nudge opens on its question).
  def initialize(user, skipped: [], first: nil)
    @user = user
    @skipped = Array(skipped).filter_map { |id| id.to_s.match?(/\A\d+\z/) ? id.to_i : nil }.uniq.first(MAX_SKIPS)
    @first = first.to_s.match?(/\A\d+\z/) ? first.to_i : nil
  end

  def cards
    @cards ||= build_cards
  end

  def current
    return @current if defined?(@current)

    waiting = cards.reject { |card| skipped.include?(card.question.id) }
    @current = waiting.find { |card| card.question.id == @first } || waiting.first
  end

  def caught_up?
    cards.empty?
  end

  def all_skipped?
    cards.any? && current.nil?
  end

  # Questions still to answer in one issue.
  def left_in(issue)
    cards.count { |card| card.issue.id == issue.id }
  end

  # The first question still to answer in an issue: the clubs list links its count there.
  def first_in(issue)
    cards.find { |card| card.issue.id == issue.id }&.question
  end

  # Where a card sits in its issue: [2, 3] for the second of three questions this member
  # gets. Answered questions count, so the number climbs as they save.
  def position_in(card)
    questions = questions_by_issue.fetch(card.issue.id, [])
    [ questions.index(card.question).to_i + 1, questions.size ]
  end

  # How many of the club's active members have really answered an issue, and of how many.
  # A count, never names: the answers stay a surprise until the newsletter.
  def answered_count(issue)
    members = issue.club.members.active
    answered = Answer.answered.where(issue_question_id: issue.issue_questions.select(:id), member_id: members.select(:id))
                     .distinct.count(:member_id)
    [ answered, members.count ]
  end

  # The skips to carry when the member skips the current card.
  def skipped_with_current
    current ? (skipped + [ current.question.id ]).uniq : skipped
  end

  # The issue that goes out soonest in the member's active clubs.
  def next_issue
    @next_issue ||= Issue.unsent.where("issues.deliver_at > ?", Time.current)
                         .joins(:club).merge(Club.active)
                         .where(club_id: user.members.active.select(:club_id))
                         .includes(:club).order(:deliver_at).first
  end

  private

  # Each open issue's questions for this member, in the answer form's order, answered or not.
  def questions_by_issue
    cards
    @questions_by_issue
  end

  def build_cards
    @questions_by_issue = {}
    issues = user.open_issues.includes(:issue_questions).to_a
    members = user.members.active.where(club_id: issues.map(&:club_id)).index_by(&:club_id)
    answered = Answer.answered
                     .where(member_id: members.values.map(&:id), issue_question_id: issues.flat_map { |issue| issue.issue_questions.map(&:id) })
                     .pluck(:issue_question_id).to_set

    issues.sort_by { |issue| [ issue.deliver_at, issue.id ] }.flat_map do |issue|
      member = members[issue.club_id]
      next [] unless member

      sections = issue.sections.map(&:to_s)
      sections -= Club.admin_only_sections.map(&:to_s) unless member.can_manage?
      questions = issue.issue_questions
                       .select { |question| question.section.in?(sections) }
                       .sort_by { |question| [ sections.index(question.section), question.id ] }
      @questions_by_issue[issue.id] = questions
      questions.reject { |question| answered.include?(question.id) }
               .map { |question| Card.new(member: member, issue: issue, question: question) }
    end
  end
end
