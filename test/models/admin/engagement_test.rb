require "test_helper"

class Admin::EngagementTest < ActiveSupport::TestCase
  setup do
    @now = Time.zone.parse("2026-12-09 12:00")
    travel_to @now
    @club = create_club(owner: users(:alice))
    @owner = @club.members.first
    @bob = add_member(@club, users(:bob))
    @carol = add_member(@club, users(:carol))
    @dan = add_member(@club, create_user(name: "Dan"))
    Member.where(club: @club).update_all(activated_at: 60.days.ago)
    Issue.update_all(sent_at: nil)
  end

  def sent_issue(sent_at:, club: @club, open_days: 14)
    issue = club.issues.create!(title: "Sent issue", open_at: sent_at - open_days.days, deliver_at: sent_at)
    issue.update_columns(sent_at: sent_at)
    issue
  end

  def answer(member, issue, content: "hi", at: nil)
    a = create_answer(member, question_for(issue), content: content)
    a.update_columns(created_at: at) if at
    a
  end

  def engagement(window: 30)
    Admin::Engagement.new(window: window, now: @now)
  end

  def week_value(series, time)
    series.to_h.fetch(time.to_date.beginning_of_week)
  end

  test "answer rate is answerers over members for issues with answers" do
    issue = sent_issue(sent_at: 3.days.ago)
    answer(@owner, issue)
    answer(@bob, issue)
    assert_equal 50, week_value(engagement.answer_rate_weekly, 3.days.ago)
  end

  test "an issue with only blank answers counts as empty, not in the answer rate" do
    issue = sent_issue(sent_at: 3.days.ago)
    answer(@bob, issue, content: "")
    assert_equal 1, week_value(engagement.empty_issues_weekly, 3.days.ago)
    assert_equal 0, week_value(engagement.answer_rate_weekly, 3.days.ago)
  end

  test "an image-only answer is a real answer" do
    issue = sent_issue(sent_at: 3.days.ago)
    issue.update_columns(sent_at: nil) # answers lock once an issue goes out
    a = create_answer(@bob, issue.issue_questions.find_by!(section: "photo_wall"), content: "")
    a.images.attach(io: StringIO.new("\x89PNG\r\n\x1A\n".b + ("\0" * 32)), filename: "p.png", content_type: "image/png")
    issue.update_columns(sent_at: 3.days.ago)
    assert_equal 25, week_value(engagement.answer_rate_weekly, 3.days.ago)
  end

  test "a member who joined after the issue went out is not counted" do
    issue = sent_issue(sent_at: 3.days.ago)
    @dan.update_columns(activated_at: 1.day.ago)
    answer(@bob, issue)
    assert_equal 33, week_value(engagement.answer_rate_weekly, 3.days.ago)
  end

  test "thin share is issues with one or two answerers over issues with answers" do
    thin = sent_issue(sent_at: 2.days.ago)
    full = sent_issue(sent_at: 1.day.ago)
    answer(@bob, thin)
    [ @owner, @bob, @carol ].each { |m| answer(m, full) }
    assert_equal 50, week_value(engagement.thin_share_weekly, 2.days.ago)
  end

  test "answer timing buckets against each issue's first reminder" do
    issue = sent_issue(sent_at: 1.day.ago, open_days: 14)
    deliver = issue.deliver_at
    answer(@owner, issue, at: deliver - 10.days)
    answer(@bob, issue, at: deliver - 5.days)
    answer(@carol, issue, at: deliver - 2.hours)
    answer(@dan, issue, at: deliver + 2.hours)

    assert_equal({ before_reminder: 1, after_reminder: 1, last_24_hours: 1, after_delivery: 1 }, engagement.answer_timing)
  end

  test "link events are counted per week and zero-filled" do
    issue = sent_issue(sent_at: 3.days.ago)
    AnalyticsEvent.record("answer_link_opened", member: @bob, issue: issue)
    AnalyticsEvent.create!(name: "answer_link_opened", created_at: 60.days.ago)

    opened = engagement.link_events_weekly.fetch("answer_link_opened")
    assert_equal 1, opened.sum(&:last)
    assert_equal 0, engagement.link_events_weekly.fetch("answer_link_saved").sum(&:last)
  end

  test "thin clubs are active clubs whose recent issues average one or two answerers" do
    2.times { |i| answer(@bob, sent_issue(sent_at: (i + 2).days.ago)) }
    paused = create_club(owner: users(:carol), title: "Napping")
    answer(paused.members.first, sent_issue(club: paused, sent_at: 2.days.ago))
    paused.update_column(:active, false)

    clubs = engagement.thin_clubs.map { |row| row[:club] }
    assert_includes clubs, @club
    assert_not_includes clubs, paused
  end

  test "baseline covers the 180 days before the first answer-link event" do
    old = sent_issue(sent_at: 20.days.ago)
    answer(@bob, old)
    recent = sent_issue(sent_at: 2.days.ago)
    [ @owner, @bob, @carol, @dan ].each { |m| answer(m, recent) }
    AnalyticsEvent.create!(name: "answer_link_opened", created_at: 10.days.ago)

    baseline = engagement.baseline
    assert_equal 25, baseline[:answer_rate]
    assert_equal 100, baseline[:thin_share]
  end
end
