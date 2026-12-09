require "test_helper"

class BroadcastTest < ActiveSupport::TestCase
  include ActiveJob::TestHelper
  include ActionMailer::TestHelper

  setup do
    @users = Array.new(2) { create_user }
    @broadcast = Broadcast.create!(subject: "News", body: "Hello", segment: "all")
  end

  def recipient_job_ids
    enqueued_jobs.select { |j| j["job_class"] == "BroadcastRecipientJob" }.map { |j| j["arguments"].first }
  end

  test "only the first claim moves a draft to sending" do
    other_copy = Broadcast.find(@broadcast.id)

    assert @broadcast.claim_for_sending!
    assert_not other_copy.claim_for_sending!
    assert_equal "sending", @broadcast.reload.status
    assert_not_nil @broadcast.started_at
  end

  test "recipient_count matches the segment" do
    assert_equal User.marketable.count, @broadcast.recipient_count
  end

  test "resume while recipient jobs are still queued sends no duplicates" do
    @broadcast.claim_for_sending!
    BroadcastDeliveryJob.perform_now(@broadcast)
    @broadcast.resume!
    perform_enqueued_jobs(only: BroadcastDeliveryJob)

    assert_emails User.count do
      perform_enqueued_jobs(only: BroadcastRecipientJob)
    end
    assert_equal "sent", @broadcast.reload.status
    assert_equal User.count, @broadcast.sent_count
  end

  test "resume marks a stale sending row unknown, does not resend it, and finalizes" do
    @broadcast.claim_for_sending!
    BroadcastDeliveryJob.perform_now(@broadcast)
    clear_enqueued_jobs
    stuck, *rest = @broadcast.recipients.order(:id).to_a
    stuck.update_columns(status: "sending")
    rest.each { |r| BroadcastRecipientJob.perform_now(r.id) }
    assert_equal "sending", @broadcast.reload.status

    travel 11.minutes do
      @broadcast.resume!
      assert_no_emails do
        perform_enqueued_jobs
      end
    end

    assert_equal "unknown", stuck.reload.status
    assert_equal "sent", @broadcast.reload.status
  end

  test "resume does not add users who joined the segment after recipients were built" do
    @broadcast.claim_for_sending!
    BroadcastDeliveryJob.perform_now(@broadcast)
    late = create_user

    @broadcast.resume!
    perform_enqueued_jobs(only: BroadcastDeliveryJob)

    assert_not @broadcast.recipients.exists?(user: late)
  end

  test "resume after a crash before rows were built creates and enqueues them" do
    @broadcast.claim_for_sending!

    @broadcast.resume!
    perform_enqueued_jobs(only: BroadcastDeliveryJob)

    assert_equal User.count, @broadcast.recipients.count
    assert_equal User.count, recipient_job_ids.size
  end

  test "resume after a crash enqueues only pending rows" do
    @broadcast.claim_for_sending!
    BroadcastDeliveryJob.perform_now(@broadcast)
    clear_enqueued_jobs
    done = @broadcast.recipients.first
    BroadcastRecipientJob.perform_now(done.id)

    @broadcast.resume!
    perform_enqueued_jobs(only: BroadcastDeliveryJob)

    assert_equal @broadcast.recipients.pending.pluck(:id).sort, recipient_job_ids.sort
    assert_not_includes recipient_job_ids, done.id
  end

  test "resume moves a failed broadcast back to sending" do
    @broadcast.update!(status: "failed", recipients_built_at: Time.current, finished_at: Time.current)

    assert @broadcast.resume!
    assert_equal "sending", @broadcast.reload.status
    assert_nil @broadcast.finished_at
  end

  test "resume is refused for drafts" do
    assert_not @broadcast.resume!
    assert_no_enqueued_jobs
  end
end
