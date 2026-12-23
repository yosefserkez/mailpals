require "test_helper"

# The day a group letter goes out: who gets what, once.
class LetterJobTest < ActiveJob::TestCase
  setup do
    @club = create_letter(owner: users(:alice))
    @alice = @club.membership(users(:alice))
    @bob = add_member(@club, users(:bob))
    @issue = @club.issues.sole
  end

  test "two writers: members get the newsletter and the honoree gets the letter, once" do
    both_write
    deliver_all

    assert_equal %w[alice@example.com bob@example.com ruth@example.org], recipients
    assert @club.reload.honoree_sent_at
    assert @issue.reload.sent?

    LetterJob.perform_now(@issue)
    assert_equal 3, ActionMailer::Base.deliveries.size
  end

  test "a delivery that fails halfway runs again without a second letter" do
    both_write
    stub_method(LetterJob, :perform_later, ->(*) { raise "queue down" }) do
      assert_raises(RuntimeError) { IssueDeliveryJob.perform_now(@issue.id) }
    end
    assert_not @issue.reload.sent?

    LetterJob.perform_now(@issue)
    deliver_all
    assert_equal 1, recipients.count("ruth@example.org")
  end

  test "when every provider refuses, the letter waits and still goes once" do
    both_write
    refusal = MailProviders::AllRefused.new([ MailProviders::Refused.new("quota", provider: "resend", kind: :quota, retry_at: 1.hour.from_now) ])
    failing(refusal) do
      assert_enqueued_with(job: LetterJob) { LetterJob.perform_now(@issue) }
    end
    assert_nil @club.reload.honoree_sent_at

    LetterJob.perform_now(@issue)
    assert_equal [ "ruth@example.org" ], recipients
  end

  test "after an error that may have sent it, it isn't sent again" do
    both_write
    failing(Net::ReadTimeout.new) { assert_raises(Net::ReadTimeout) { LetterJob.perform_now(@issue) } }
    LetterJob.perform_now(@issue)
    assert_empty recipients
  end

  test "one writer: the owner gets a copy to pass on" do
    create_answer(@bob, question_for(@issue), content: "She taught me chess")
    deliver_all
    assert_equal %w[alice@example.com alice@example.com bob@example.com], recipients
    copy = copy_for_owner
    assert_match "at least 2 people", copy.html_part.body.to_s
    assert_match "She taught me chess", copy.html_part.body.to_s
    assert_nil @club.reload.honoree_sent_at
  end

  test "blank answers and people who haven't joined don't count as writers" do
    create_answer(@alice, question_for(@issue))
    create_answer(@bob, question_for(@issue), content: "  ")
    pending = add_member(@club, users(:carol), active: false)
    create_answer(pending, question_for(@issue))
    deliver_all
    assert_not_includes recipients, "ruth@example.org"
  end

  test "no address: the owner gets a copy to pass on" do
    @club.update!(honoree_email: nil)
    both_write
    deliver_all
    assert_match "Forward this email", copy_for_owner.html_part.body.to_s
  end

  test "nobody wrote: no newsletter, no crickets, no countdown, and only the owner hears" do
    perform_enqueued_jobs(only: LETTER_JOBS) { assert_equal :unwritten, @issue.deliver }
    assert_equal [ "alice@example.com" ], recipients
    assert_equal "A letter for Ruth: nobody wrote in", ActionMailer::Base.deliveries.sole.subject
    assert @issue.reload.sent?
    assert_equal 0, @club.reload.empty_issue_count
    assert @club.active?
    assert_equal 1, @club.issues.count
  end

  test "someone who took the honoree's address after joining isn't mailed a letter" do
    both_write
    users(:bob).update!(email: "ruth@example.org")
    perform_enqueued_jobs(only: LETTER_JOBS) { LetterJob.perform_now(@issue) }
    assert_equal [ "alice@example.com" ], recipients
  end

  test "an owner whose address isn't confirmed sends no letter to a stranger" do
    both_write
    users(:alice).update_column(:verified, false)
    perform_enqueued_jobs(only: LETTER_JOBS) { LetterJob.perform_now(@issue) }
    assert_not_includes recipients, "ruth@example.org"
  end

  test "an address that reported a letter as spam, or got several lately, gets no more" do
    both_write
    log = { mailer: "LetterMailer", action: "letter", to: "ruth@example.org" }
    SentEmail.create!(**log, created_at: 1.year.ago, complained_at: 1.year.ago)
    assert_equal :blocked, HonoreeLetter.new(@issue).obstacle
    SentEmail.delete_all
    HonoreeLetter::MAX_PER_ADDRESS.times { SentEmail.create!(**log, created_at: 2.days.ago) }
    assert_equal :blocked, HonoreeLetter.new(@issue).obstacle
    SentEmail.update_all(created_at: 2.months.ago)
    assert_nil HonoreeLetter.new(@issue).obstacle
  end

  test "a paused letter mails nobody" do
    both_write
    @club.update!(active: false)
    perform_enqueued_jobs(only: LETTER_JOBS) { LetterJob.perform_now(@issue) }
    assert_empty recipients
  end

  test "the letter still goes when the owner already kept the club going" do
    both_write
    @issue.deliver
    @club.reload.keep_going!
    LetterJob.perform_now(@issue)
    assert_includes recipients, "ruth@example.org"
  end

  test "a normal club never sends one" do
    club = create_club(owner: users(:alice))
    create_answer(club.members.first, question_for(current_issue_for(club)))
    assert_no_enqueued_jobs(only: LetterJob) { current_issue_for(club).deliver }
  end

  private

  LETTER_JOBS = [ NotificationJob, MailDeliveryJob, LetterJob ].freeze

  def both_write
    create_answer(@alice, question_for(@issue), content: "The lemon cake")
    create_answer(@bob, question_for(@issue), content: "She taught me chess")
  end

  def deliver_all
    perform_enqueued_jobs(only: LETTER_JOBS) { IssueDeliveryJob.perform_now(@issue.id) }
  end

  def recipients
    ActionMailer::Base.deliveries.flat_map(&:to).sort
  end

  def copy_for_owner
    ActionMailer::Base.deliveries.find { |mail| mail.subject.include?("to pass on") } || flunk("no copy for the owner")
  end

  # The delivery method raises, as a mail provider would.
  def failing(error)
    original = Mail::TestMailer.instance_method(:deliver!)
    Mail::TestMailer.define_method(:deliver!) { |_mail| raise error }
    yield
  ensure
    Mail::TestMailer.define_method(:deliver!, original)
  end
end
