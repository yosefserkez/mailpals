# The questions a member still has to answer, across every open issue of their active
# clubs, as a deck of cards at the top of home. Soonest delivery first, then each issue's
# own question order (the answer form's). A question with a real answer (Answer.answered)
# is done. Announcements are only for club admins. Issues the member sits out (IssueSkip)
# stay out.
#
# The deck is a circle: the current card on top, then the ones after it, then round to the
# ones before (#deck). up_next_controller.js turns it; without JavaScript only the top card
# is used, and Skip for now reloads home with skip[]. Skips last for this visit only: they
# ride in the request, never the database.
class UpNext
  Card = Data.define(:member, :issue, :question)
  MAX_SKIPS = 200
  # Each card is a whole form with its photo tiles, so the page holds only this many:
  # the current card, the ones after it, and the last DECK_BEHIND before it, so the deck
  # turns both ways. Past those, up_next_controller.js loads the deck again around the
  # card it's turning to (each card knows its neighbours, #neighbours).
  DECK_SIZE = 10
  DECK_BEHIND = 3

  attr_reader :user, :skipped

  # first: a question to show first, when it's in the queue (a nudge opens on its question).
  # after: a question just saved; the card after it in the circle goes on top.
  def initialize(user, skipped: [], first: nil, after: nil)
    @user = user
    @skipped = Array(skipped).filter_map { |id| id.to_s.match?(/\A\d+\z/) ? id.to_i : nil }.uniq.first(MAX_SKIPS)
    @first = first.to_s.match?(/\A\d+\z/) ? first.to_i : nil
    @after = after.to_s.match?(/\A\d+\z/) ? after.to_i : nil
  end

  def cards
    @cards ||= build_cards
  end

  def current
    return @current if defined?(@current)

    waiting = cards.reject { |card| skipped.include?(card.question.id) }
    @current = waiting.find { |card| card.question.id == @first } || following(waiting) || waiting.first
  end

  # The cards on the page: the current one on top, then round the circle. With more than
  # DECK_SIZE, the ones after it and then the last DECK_BEHIND before it, so the page's own
  # circle turns back to the one before as well as on to the next.
  def deck
    @deck ||= if current
      at = cards.index(current)
      circle = cards.drop(at) + cards.take(at)
      circle.size <= DECK_SIZE ? circle : circle.first(DECK_SIZE - DECK_BEHIND) + circle.last(DECK_BEHIND)
    else
      []
    end
  end

  # The question before and after a card in the whole circle, across all clubs.
  def neighbours(card)
    at = cards.index(card).to_i
    [ cards[at - 1].question.id, cards[(at + 1) % cards.size].question.id ]
  end

  # The member's saved answer to a card's question (blank ones too), or a new one to fill.
  def saved_answer_for(card)
    saved_answers[card.question.id] || Answer.new(member: card.member, issue_question: card.question)
  end

  def draft_for(card)
    drafts[card.question.id]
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

  # A card's place among everything the member has to answer, across all their clubs, and
  # how many that is: the pill on each card ("3 of 14").
  def place_of(card)
    [ cards.index(card).to_i + 1, cards.size ]
  end

  # How many of the club's active members have really answered an issue, and of how many.
  # A count, never names: the answers stay a surprise until the newsletter.
  def answered_count(issue)
    (@answered_counts ||= {})[issue.id] ||= count_answered(issue)
  end

  # The skips to carry when the member skips a card without JavaScript (a reload).
  def skipped_with(card)
    (skipped + [ card.question.id ]).uniq
  end

  # The issue that goes out soonest in the member's active clubs.
  def next_issue
    @next_issue ||= Issue.unsent.where("issues.deliver_at > ?", Time.current)
                         .joins(:club).merge(Club.active)
                         .where(club_id: user.members.active.select(:club_id))
                         .includes(:club).order(:deliver_at).first
  end

  private

  def count_answered(issue)
    members = issue.club.members.active
    answered = Answer.answered.where(issue_question_id: issue.issue_questions.select(:id), member_id: members.select(:id))
                     .distinct.count(:member_id)
    [ answered, members.count ]
  end

  # The first waiting card after the question just saved, in the cards' order, round to the
  # start. Answered questions keep their place in that order.
  def following(waiting)
    return unless @after

    order = questions_by_issue.values.flatten.map(&:id)
    at = order.index(@after) or return
    waiting.find { |card| order.index(card.question.id) > at }
  end

  def saved_answers
    @saved_answers ||= Answer.where(member_id: deck.map { |card| card.member.id }, issue_question_id: deck.map { |card| card.question.id })
                             .index_by(&:issue_question_id)
  end

  def drafts
    @drafts ||= AnswerDraft.includes(images_attachments: :blob)
                           .where(member_id: deck.map { |card| card.member.id }, issue_question_id: deck.map { |card| card.question.id })
                           .index_by(&:issue_question_id)
  end

  # Each open issue's questions for this member, in the answer form's order, answered or not.
  def questions_by_issue
    cards
    @questions_by_issue
  end

  def build_cards
    @questions_by_issue = {}
    issues = user.open_issues.where.not(id: IssueSkip.for_user(user).select(:issue_id)).includes(:issue_questions).to_a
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
