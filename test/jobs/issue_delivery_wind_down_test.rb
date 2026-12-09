require "test_helper"

# What happens when an issue reaches its delivery time with no real answers.
class IssueDeliveryWindDownTest < ActiveJob::TestCase
  setup do
    @owner_user = users(:alice)
  end

  test "an issue with one real answer sends newsletters and resets the countdown" do
    club = weekly_club
    club.update_columns(empty_issue_count: 2, first_empty_issue_at: 2.weeks.ago)
    issue = next_issue(club)
    create_answer(club.membership(users(:bob)), question_for(issue), content: "Here's my week")

    actions = deliver_next(club)

    assert_equal [ "IssueMailer#deliver_issue" ] * 2, actions
    assert_equal 0, club.reload.empty_issue_count
    assert_nil club.first_empty_issue_at
  end

  test "blank answers do not count as answers" do
    club = weekly_club
    create_answer(club.membership(users(:bob)), question_for(next_issue(club)), content: "")

    actions = deliver_next(club)

    assert_equal [ "ClubActivityMailer#quiet_issue" ] * 2, actions
    assert_equal 1, club.reload.empty_issue_count
  end

  test "weekly club: crickets, last call, then a nap" do
    club = weekly_club

    assert_equal [ "ClubActivityMailer#quiet_issue" ] * 2, deliver_next(club)
    assert_equal [ 2, 2 ], last_issues_left
    assert_equal [ "ClubActivityMailer#quiet_issue" ] * 2, deliver_next(club)
    assert_equal [ 1, 1 ], last_issues_left

    third = next_issue(club)
    assert_equal [ "ClubActivityMailer#napping" ] * 2, deliver_next(club)

    club.reload
    assert club.paused_for_inactivity?
    assert third.reload.sent?, "the issue that triggered the pause stays as a sent issue"
    assert_equal 0, club.issues.unsent.count
  end

  test "daily club: first notice, silence, last call on day 14, nap on day 15" do
    club = create_club(owner: @owner_user, delivery_frequency: 1)
    add_member(club, users(:bob))

    sent = (1..15).map { |day| [ day, deliver_next(club) ] }.to_h

    assert_equal [ "ClubActivityMailer#quiet_issue" ] * 2, sent[1]
    (2..13).each { |day| assert_empty sent[day], "day #{day} should send nothing" }
    assert_equal [ "ClubActivityMailer#quiet_issue" ] * 2, sent[14]
    assert_equal [ "ClubActivityMailer#napping" ] * 2, sent[15]
    assert club.reload.paused_for_inactivity?
  end

  test "daily club's first notice counts 14 issues left" do
    club = create_club(owner: @owner_user, delivery_frequency: 1)
    deliver_next(club)
    assert_equal [ 14 ], last_issues_left
  end

  test "daily club whose quiet run crosses a DST change still pauses on day 15" do
    travel_to Time.zone.parse("2027-03-01 12:00 UTC")
    club = create_club(owner: @owner_user, delivery_frequency: 1)
    assert_equal "Eastern Time (US & Canada)", club.timezone
    sent = (1..15).map { deliver_next(club) }
    assert_equal [ "ClubActivityMailer#quiet_issue" ], sent[13]
    assert_equal [ "ClubActivityMailer#napping" ], sent[14]
  end

  test "monthly club pauses on the third empty issue" do
    club = create_club(owner: @owner_user, delivery_frequency: 28)
    deliver_next(club)
    deliver_next(club)
    assert_equal [ "ClubActivityMailer#napping" ], deliver_next(club)
    assert club.reload.paused_for_inactivity?
  end

  test "pending members get nothing at any step" do
    club = weekly_club
    add_member(club, users(:carol), active: false)
    assert_equal 2, deliver_next(club).size
  end

  test "manual send of an empty issue reports the outcome" do
    club = weekly_club
    assert_equal :quiet, next_issue(club).deliver
  end

  private

  def weekly_club
    club = create_club(owner: @owner_user, delivery_frequency: 7)
    add_member(club, users(:bob))
    club
  end

  def next_issue(club)
    club.issues.unsent.order(:deliver_at).first
  end

  # Delivers the club's next issue at its delivery time and returns the emails it queued.
  def deliver_next(club)
    issue = next_issue(club)
    return [] unless issue
    clear_enqueued_jobs
    travel_to(issue.deliver_at + 1.minute)
    IssueDeliveryJob.perform_now(issue.id)
    enqueued_mail.map { |job| job[:args].first(2).join("#") }
  end

  def enqueued_mail
    enqueued_jobs.select { |job| job["job_class"] == "ActionMailer::MailDeliveryJob" || job[:job] == ActionMailer::MailDeliveryJob }
  end

  def last_issues_left
    enqueued_mail.map { |job| job[:args].last["args"].last }
  end
end
