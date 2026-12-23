require "test_helper"

# The recurring-club paths (schedule, pause, settings), walked with a club that runs once.
class OneOffClubTest < ActiveSupport::TestCase
  setup do
    @club = create_letter(owner: users(:alice))
    @bob = add_member(@club, users(:bob))
    @issue = @club.issues.sole
  end

  test "never makes a second issue" do
    @club.generate_issues
    assert_equal 1, @club.issues.count
    create_answer(@bob, question_for(@issue))
    @issue.deliver
    assert_equal 1, @club.issues.count
  end

  test "a schedule or zone change never moves the letter" do
    assert_no_changes -> { @issue.reload.deliver_at } do
      @club.update!(delivery_frequency: 1, delivery_day: 3, delivery_time: 18, timezone: "Tokyo")
    end
  end

  test "a pause keeps the letter and what people wrote, and holds it back" do
    create_answer(@bob, question_for(@issue))
    @club.update!(active: false)
    assert_equal [ @issue ], @club.issues.unsent.to_a
    assert_equal 1, @issue.answers.answered.count

    travel_to @issue.deliver_at + 1.minute
    assert_no_enqueued_emails { IssueDeliveryJob.perform_now(@issue.id) }
    assert_not @issue.reload.sent?
  end

  test "waking it before the day changes nothing" do
    @club.update!(active: false)
    assert_no_changes -> { @issue.reload.deliver_at } do
      @club.update!(active: true)
    end
    assert_equal 1, @club.issues.count
  end

  test "waking it after the day sends it the next morning" do
    @club.update!(active: false)
    travel_to @issue.deliver_at + 2.days
    @club.update!(active: true)

    local = @issue.reload.deliver_at.in_time_zone(@club.timezone)
    assert_equal [ Time.current.in_time_zone(@club.timezone).to_date + 1, 8 ], [ local.to_date, local.hour ]
    assert_enqueued_with(job: IssueDeliveryJob, args: [ @issue.id ], at: @issue.deliver_at)
  end

  test "the honoree can't be a member, and a member can't become the honoree" do
    ruth = create_user(name: "Ruth", email: "ruth@example.org")
    assert_not @club.members.build(user: ruth, activated_at: Time.current).valid?
    assert_not @club.update(honoree_email: "BOB@example.com")
    assert_not @club.reload.update(honoree_email: "alice@example.com")
    assert @club.reload.update(honoree_email: "grandma@example.org")
  end

  test "the honoree can't change once the letter is out" do
    @issue.deliver
    assert_not @club.reload.update(honoree_email: "other@example.org")
    assert_not @club.reload.update(honoree_name: "Someone else")
  end

  test "keep_going! makes it a normal club without the honoree" do
    assert_not @club.keep_going!, "not before the letter is out"
    create_answer(@bob, question_for(@issue))
    @issue.deliver

    assert @club.keep_going!
    assert_not @club.reload.one_off?
    assert_equal 2, @club.issues.unsent.count
    assert_equal "Issue #2", @club.current_issue.title
    assert @club.current_issue.questions.any?
    assert_equal %w[alice@example.com bob@example.com], @club.members.map(&:email).sort
    assert_no_difference("Issue.count") { assert_not @club.keep_going! }

    ruth = create_user(name: "Ruth", email: "ruth@example.org")
    assert @club.members.create(user: ruth, activated_at: Time.current).persisted?, "can be invited afterwards"
  end

  test "counts toward the owner's club limit" do
    2.times { create_letter(owner: users(:alice)) }
    assert_not users(:alice).can_create_club?
  end
end
