require "test_helper"

class NudgePlannerTest < ActiveSupport::TestCase
  ZONE = ActiveSupport::TimeZone["Eastern Time (US & Canada)"]

  setup do
    travel_to ZONE.parse("2026-12-14 12:20") # a Monday, noon in Bob's zone: a default good hour
    @bob = users(:bob)
    @club = create_club(owner: users(:alice), title: "Book Club")
    @member = add_member(@club, @bob)
    @issue = current_issue_for(@club)
    @issue.update_columns(open_at: 2.days.ago, deliver_at: 4.days.from_now)
    @cards = UpNext.new(@bob).cards.map(&:question)
    subscribe_device(@bob)
  end

  def plan(user = @bob)
    with_web_push { NudgePlanner.new(user).run! }
  end

  def pushes
    enqueued_jobs.select { |job| job[:job] == PushDeliveryJob }.map { |job| job[:args].last["notification"] }
  end

  def second_club(title: "Family", deliver_in: 5.days)
    club = create_club(owner: users(:alice), title: title)
    add_member(club, @bob)
    current_issue_for(club).tap { |issue| issue.update_columns(open_at: 2.days.ago, deliver_at: deliver_in.from_now) }
  end

  test "one answer is enough: no more nudges for that issue" do
    create_answer(@member, @cards.last).update_columns(updated_at: 1.day.ago)
    assert_nil plan
    assert_not_empty UpNext.new(@bob).cards
  end

  test "nudges one question: the first in Up next, as the question itself" do
    nudge = plan
    assert_equal @cards.first, nudge.issue_question
    assert_equal @member, nudge.member

    push = pushes.sole
    assert_equal "Book Club", push["title"]
    assert_equal "http://example.com/icons/doodles/draft.png", push["icon"]
    assert_equal @cards.first.prompt, push["body"]
    assert_equal "answer-nudge", push["tag"]
    url = "http://example.com/clubs?n=#{nudge.id}&push=answer&question=#{@cards.first.id}"
    assert_equal url, push["navigate"]
    assert_equal [ "Answer", "Not this one" ], push["actions"].map { |action| action["title"] }
    assert push["actions"].all? { |action| action["navigate"] == url }, "every action still opens the question where buttons can't post"
    assert_match %r{\Ahttp://example.com/nudges/.+/decline\z}, push.dig("data", "decline_url")
  end

  test "never nudges about an issue the member sits out" do
    IssueSkip.sit_out!(@member, @issue)
    assert_nil plan
  end

  test "a section question reads as the section, then its prompt" do
    photo = @issue.issue_questions.find_by!(section: "photo_wall")
    (@cards - [ photo ]).each { |question| Nudge.create!(user: @bob, member: @member, issue_question: question, sent_at: 3.days.ago, declined_at: 3.days.ago) }

    plan
    assert_equal "Photo Wall: #{photo.prompt}", pushes.sole["body"]
  end

  test "several clubs open at once still get one nudge, not a blast" do
    second_club
    plan
    assert_equal 1, pushes.size
    assert_nil plan, "and nothing more in the same hour"
    assert_equal 1, pushes.size
  end

  test "waits outside waking hours and outside the member's good hours" do
    travel_to ZONE.parse("2026-12-14 22:20")
    assert_nil plan
    travel_to ZONE.parse("2026-12-14 15:20")
    assert_nil plan
    assert_equal 0, Nudge.count
  end

  test "learns the hours a member tends to answer" do
    other = create_club(owner: users(:alice), title: "Old Friends")
    old_member = add_member(other, @bob)
    current_issue_for(other).issue_questions.first(5).each_with_index do |question, day|
      create_answer(old_member, question).update_columns(updated_at: ZONE.parse("2026-12-0#{day + 1} 15:10"), created_at: ZONE.parse("2026-12-0#{day + 1} 15:10"))
    end

    assert_equal [ 15 ], NudgePlanner.new(@bob).good_hours(ZONE).first(1)
    assert_nil plan, "noon isn't one of Bob's hours any more"
    travel_to ZONE.parse("2026-12-14 15:20")
    assert plan
  end

  test "waits while the member is busy answering" do
    create_answer(@member, @cards.last).update_columns(updated_at: 30.minutes.ago)
    assert_nil plan
  end

  test "spaces nudges out, wider when the deadline is far, and moves on to a fresh question" do
    first = plan
    travel_to ZONE.parse("2026-12-14 19:20")
    assert_nil plan, "24 hours apart with days to go"

    travel_to ZONE.parse("2026-12-15 12:20")
    second = plan
    assert second
    assert_not_equal first.issue_question, second.issue_question
  end

  test "on the last day it nudges at any waking hour, sooner, and says when it goes out" do
    @issue.update_columns(deliver_at: 5.hours.from_now + 3.hours) # Monday 20:20
    travel_to ZONE.parse("2026-12-14 15:20")
    plan
    assert_equal "Book Club", pushes.sole["title"]
    assert_equal "http://example.com/icons/doodles/alarm.png", pushes.sole["icon"]
    assert_equal "Goes out in about 5 hours. #{@cards.first.prompt}", pushes.sole["body"]

    travel_to ZONE.parse("2026-12-14 19:20")
    assert_nil plan, "an ignored nudge doubles even the last day's gap, to 8 hours"
    Nudge.last.update!(opened_at: ZONE.parse("2026-12-14 15:30"))
    assert plan, "an opened one keeps it at 4 hours"
  end

  test "backs off after nudges that were ignored" do
    @issue.update_columns(deliver_at: 6.days.from_now)
    Nudge.create!(user: @bob, member: @member, issue_question: @cards.second, sent_at: 48.hours.ago)
    last = Nudge.create!(user: @bob, member: @member, issue_question: @cards.third, sent_at: 24.hours.ago)
    assert_nil plan, "two ignored nudges make the gap 4 days"

    last.update!(opened_at: 23.hours.ago)
    assert plan, "an opened nudge resets it"
  end

  test "a question turned down is never nudged again" do
    Nudge.create!(user: @bob, member: @member, issue_question: @cards.first, sent_at: 2.days.ago, declined_at: 2.days.ago)
    assert_equal @cards.second, plan.issue_question
  end

  test "a question is nudged twice at most, and the second time only on its last day" do
    @cards.each { |question| Nudge.create!(user: @bob, member: @member, issue_question: question, sent_at: 2.days.ago, opened_at: 2.days.ago) }
    assert_nil plan, "each has had its one nudge"

    @issue.update_columns(deliver_at: 6.hours.from_now)
    assert plan, "the last day allows a second"

    @cards.each { |question| Nudge.create!(user: @bob, member: @member, issue_question: question, sent_at: 2.days.ago, opened_at: 2.days.ago) }
    travel 5.hours
    assert_nil plan, "never a third"
  end

  test "rotates clubs: the next nudge prefers another club" do
    family = second_club(deliver_in: 5.days)
    Nudge.create!(user: @bob, member: @member, issue_question: @cards.first, sent_at: 25.hours.ago, opened_at: 25.hours.ago)
    assert_equal family, plan.issue_question.issue
  end

  test "leaves a brand-new issue alone for a day" do
    @issue.update_columns(open_at: 3.hours.ago)
    assert_nil plan
  end

  test "nothing without a device or with push off" do
    @bob.push_subscriptions.delete_all
    assert_nil plan
    subscribe_device(@bob)
    assert_nil NudgePlanner.new(@bob).run!, "push is off outside with_web_push"
    assert_equal 0, Nudge.count
  end

  test "nothing when the member is caught up" do
    @cards.each { |question| create_answer(@member, question).update_columns(updated_at: 1.day.ago) }
    assert_nil plan
  end
end
