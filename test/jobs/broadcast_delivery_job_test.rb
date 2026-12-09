require "test_helper"

class BroadcastDeliveryJobTest < ActiveJob::TestCase
  setup do
    @users = Array.new(3) { create_user }
    @broadcast = Broadcast.create!(subject: "News", body: "Hello", segment: "all", status: "sending", started_at: Time.current)
  end

  test "running twice creates one recipient row per user" do
    BroadcastDeliveryJob.perform_now(@broadcast)
    BroadcastDeliveryJob.perform_now(@broadcast)

    assert_equal User.count, @broadcast.recipients.count
    assert_equal User.count, @broadcast.recipients.distinct.count(:user_id)
    assert_not_nil @broadcast.reload.recipients_built_at
    assert_equal User.count, @broadcast.recipients_count
  end

  test "recipient jobs are enqueued with increasing delays" do
    freeze_time do
      BroadcastDeliveryJob.perform_now(@broadcast)

      jobs = enqueued_jobs.select { |j| j["job_class"] == "BroadcastRecipientJob" }
      assert_equal User.count, jobs.size
      times = jobs.map { |j| j["scheduled_at"] ? Time.iso8601(j["scheduled_at"]) : Time.current }
      assert_equal times.sort, times
      assert_equal times.size, times.uniq.size
      assert_operator times.last - times.first, :>=, (User.count - 1) * 0.5
    end
  end
end
