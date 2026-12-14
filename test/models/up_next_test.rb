require "test_helper"

class UpNextTest < ActiveSupport::TestCase
  setup do
    @alice = users(:alice)
    @bob = users(:bob)
    @club = create_club(owner: @alice, title: "Book Club")
    @member = add_member(@club, @bob)
    @issue = current_issue_for(@club)
  end

  def questions_in_form_order(issue, member)
    issue.sections_questions_answers(member).flat_map { |section| section[:questions].map { |q| q[:question] } }
  end

  test "goes through the issue's questions in the answer form's order" do
    up_next = UpNext.new(@bob)
    assert_equal questions_in_form_order(@issue, @member), up_next.cards.map(&:question)
    assert_equal @issue, up_next.current.issue
    assert_equal @member, up_next.current.member
  end

  test "leaves out announcements for members and keeps them for admins" do
    assert_not UpNext.new(@bob).cards.any? { |card| card.question.section == "announcements" }
    assert UpNext.new(@alice).cards.any? { |card| card.question.section == "announcements" }
  end

  test "skips questions with a real answer, not ones saved blank" do
    first, second = UpNext.new(@bob).cards.first(2).map(&:question)
    create_answer(@member, first)
    create_answer(@member, second, content: "")

    cards = UpNext.new(@bob).cards.map(&:question)
    assert_not_includes cards, first
    assert_includes cards, second
  end

  test "orders issues by the soonest delivery" do
    later = create_club(owner: create_user, title: "Later Club")
    add_member(later, @bob)
    soon = create_club(owner: create_user, title: "Soon Club")
    add_member(soon, @bob)
    current_issue_for(later).update_columns(deliver_at: 5.days.from_now)
    current_issue_for(@club).update_columns(deliver_at: 3.days.from_now)
    current_issue_for(soon).update_columns(deliver_at: 1.day.from_now)

    assert_equal [ "Soon Club", "Book Club", "Later Club" ], UpNext.new(@bob).cards.map { |card| card.issue.club.title }.uniq
  end

  test "leaves out paused clubs, pending invites and sent issues" do
    paused = create_club(owner: create_user, title: "Paused")
    add_member(paused, @bob)
    paused.update!(active: false)
    invited = create_club(owner: create_user, title: "Invited")
    add_member(invited, @bob, active: false)
    sent = create_club(owner: create_user, title: "Sent")
    add_member(sent, @bob)
    current_issue_for(sent).update_columns(sent_at: Time.current)

    assert_equal [ "Book Club" ], UpNext.new(@bob).cards.map { |card| card.issue.club.title }.uniq
  end

  test "a skip moves past the card for this visit" do
    first, second = UpNext.new(@bob).cards.first(2)
    up_next = UpNext.new(@bob, skipped: [ first.question.id ])
    assert_equal second.question, up_next.current.question
    assert_equal [ first.question.id ], up_next.skipped
  end

  test "skipping everything is not the same as being caught up" do
    ids = UpNext.new(@bob).cards.map { |card| card.question.id }
    up_next = UpNext.new(@bob, skipped: ids)
    assert_nil up_next.current
    assert up_next.all_skipped?
    assert_not up_next.caught_up?
  end

  test "caught up once every question has a real answer" do
    UpNext.new(@bob).cards.each { |card| create_answer(@member, card.question) }
    up_next = UpNext.new(@bob)
    assert up_next.caught_up?
    assert_nil up_next.current
    assert_equal @issue, up_next.next_issue
  end

  test "a card's place counts across everything to answer, in every club" do
    up_next = UpNext.new(@bob)
    total = up_next.cards.size
    assert_equal [ 1, total ], up_next.place_of(up_next.current)
    assert_equal [ total, total ], up_next.place_of(up_next.cards.last)

    create_answer(@issue.club.membership(@bob), up_next.current.question)
    up_next = UpNext.new(@bob)
    assert_equal [ 1, total - 1 ], up_next.place_of(up_next.current)
    assert_equal up_next.current.question, up_next.first_in(@issue)
  end

  test "counts questions left per issue" do
    up_next = UpNext.new(@bob)
    total = up_next.cards.size
    create_answer(@member, up_next.current.question)
    assert_equal total - 1, UpNext.new(@bob).left_in(@issue)
  end


  test "the deck is every waiting card, the current one on top, round in a circle" do
    ids = UpNext.new(@bob).cards.map { |card| card.question.id }
    assert_operator ids.size, :>, 2
    assert_equal ids, UpNext.new(@bob).deck.map { |card| card.question.id }

    deck = UpNext.new(@bob, first: ids.third).deck.map { |card| card.question.id }
    assert_equal ids.drop(2) + ids.take(2), deck
  end

  test "the deck holds at most DECK_SIZE cards" do
    2.times do |n|
      club = create_club(owner: create_user, title: "More #{n}")
      add_member(club, @bob)
    end
    up_next = UpNext.new(@bob)
    ids = up_next.cards.map { |card| card.question.id }
    assert_operator ids.size, :>, UpNext::DECK_SIZE
    ahead = UpNext::DECK_SIZE - UpNext::DECK_BEHIND
    assert_equal ids.first(ahead) + ids.last(UpNext::DECK_BEHIND), up_next.deck.map { |card| card.question.id },
                 "the cards after the top one, then the last few before it, so the deck turns both ways"
  end

  test "each card knows the questions before and after it in the whole circle" do
    up_next = UpNext.new(@bob)
    cards = up_next.cards
    assert_equal [ cards.last.question.id, cards.second.question.id ], up_next.neighbours(cards.first)
    assert_equal [ cards[-2].question.id, cards.first.question.id ], up_next.neighbours(cards.last)
  end

  test "after a saved question, the card after it in the circle is on top" do
    cards = UpNext.new(@bob).cards
    create_answer(@member, cards.second.question)
    assert_equal cards.third.question, UpNext.new(@bob, after: cards.second.question.id).current.question

    assert_equal cards.first.question, UpNext.new(@bob, after: cards.last.question.id).current.question
    assert_equal cards.first.question, UpNext.new(@bob, after: "nope").current.question
  end

  test "the deck finds each card's saved answer and draft" do
    first, second = UpNext.new(@bob).cards.first(2).map(&:question)
    create_answer(@member, first, content: "")
    AnswerDraft.create!(member: @member, issue_question: second, content: "Half")
    up_next = UpNext.new(@bob)
    card = up_next.deck.find { |each| each.question == first }
    assert_predicate up_next.saved_answer_for(card), :persisted?
    assert_nil up_next.draft_for(card)
    other = up_next.deck.find { |each| each.question == second }
    assert_equal "Half", up_next.draft_for(other).content
    assert_predicate up_next.saved_answer_for(other), :new_record?
  end

  test "drops skip ids that are not numbers" do
    up_next = UpNext.new(@bob, skipped: [ "x", "12", nil, "" ])
    assert_equal [ 12 ], up_next.skipped
  end
end
