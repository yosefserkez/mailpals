require "test_helper"

class Admin::BroadcastsControllerTest < ActionDispatch::IntegrationTest
  include ActiveJob::TestHelper

  admin_emails "admin@example.com"

  setup do
    @admin = create_admin
    @members = Array.new(2) { create_user }
    @broadcast = Broadcast.create!(subject: "News", body: "<script>alert(1)</script>**hi**", segment: "all", created_by: @admin)
    sign_in_as @admin
  end

  def deliver_params(broadcast = @broadcast)
    { confirmation: "SEND", expected_count: broadcast.recipient_count }
  end

  test "create saves a draft and writes an audit row" do
    assert_difference -> { AdminAction.where(action: "broadcast.create").count }, 1 do
      post admin_broadcasts_path, params: { broadcast: { subject: "Hi", body: "Body", segment: "no_clubs" } }
    end
    broadcast = Broadcast.last
    assert_redirected_to admin_broadcast_path(broadcast)
    assert_equal "draft", broadcast.status
    assert_equal @admin, broadcast.created_by
  end

  test "deliver claims the broadcast once, enqueues one job and writes one audit row" do
    assert_enqueued_jobs 1, only: BroadcastDeliveryJob do
      assert_difference -> { AdminAction.where(action: "broadcast.deliver").count }, 1 do
        post deliver_admin_broadcast_path(@broadcast), params: deliver_params
        post deliver_admin_broadcast_path(@broadcast), params: deliver_params
      end
    end
    assert_equal "sending", @broadcast.reload.status
  end

  test "deliver without the typed confirmation does nothing" do
    assert_no_enqueued_jobs do
      post deliver_admin_broadcast_path(@broadcast), params: { confirmation: "send it", expected_count: @broadcast.recipient_count }
    end
    assert_equal "draft", @broadcast.reload.status
  end

  test "deliver with a stale recipient count does nothing" do
    expected = @broadcast.recipient_count
    create_user

    post deliver_admin_broadcast_path(@broadcast), params: { confirmation: "SEND", expected_count: expected }
    assert_equal "draft", @broadcast.reload.status
  end

  test "resume writes an audit row and enqueues delivery" do
    @broadcast.update!(status: "failed", recipients_built_at: Time.current)

    assert_enqueued_jobs 1, only: BroadcastDeliveryJob do
      assert_difference -> { AdminAction.where(action: "broadcast.resume").count }, 1 do
        post resume_admin_broadcast_path(@broadcast)
      end
    end
    assert_equal "sending", @broadcast.reload.status
  end

  test "editing a broadcast that is sending is refused" do
    @broadcast.update!(status: "sending")

    patch admin_broadcast_path(@broadcast), params: { broadcast: { subject: "Changed" } }
    assert_redirected_to admin_broadcast_path(@broadcast)
    assert_equal "News", @broadcast.reload.subject

    get edit_admin_broadcast_path(@broadcast)
    assert_redirected_to admin_broadcast_path(@broadcast)
  end

  test "destroy removes a draft and writes an audit row" do
    assert_difference -> { AdminAction.where(action: "broadcast.delete").count }, 1 do
      delete admin_broadcast_path(@broadcast)
    end
    assert_not Broadcast.exists?(@broadcast.id)
  end

  test "test send delivers only to the admin and creates no recipient rows" do
    assert_difference -> { AdminAction.where(action: "broadcast.test_send").count }, 1 do
      perform_enqueued_jobs { post test_send_admin_broadcast_path(@broadcast) }
    end

    assert_equal [ [ @admin.email ] ], ActionMailer::Base.deliveries.map(&:to)
    assert_equal "[TEST] News", ActionMailer::Base.deliveries.last.subject
    assert_equal 0, @broadcast.recipients.count
    assert_equal "draft", @broadcast.reload.status
  end

  test "preview renders the sanitized body in a sandboxed iframe" do
    get preview_admin_broadcast_path(@broadcast)
    assert_response :success
    iframe = css_select("iframe[sandbox]").first
    assert iframe
    assert_includes iframe["srcdoc"], "<strong>hi</strong>"
    assert_not_includes iframe["srcdoc"], "<script"
  end

  test "recipient_count returns the segment size" do
    get recipient_count_admin_broadcasts_path(segment: "all")
    assert_response :success
    assert_match(/#{User.marketable.count} recipients/, response.body)

    get recipient_count_admin_broadcasts_path(broadcast: { segment: "club_managers" })
    assert_match(/0 recipients/, response.body)
  end

  test "compose form renders" do
    get new_admin_broadcast_path
    assert_response :success
    assert_select "turbo-frame#recipient_count"
  end

  test "show lists recipients filtered by status" do
    @broadcast.update!(status: "sending", recipients_built_at: Time.current)
    @broadcast.recipients.create!(user: @members.first, status: "sent")
    @broadcast.recipients.create!(user: @members.last, status: "failed", error: "boom")

    get admin_broadcast_path(@broadcast, status: "failed")
    assert_response :success
    assert_select "td", text: @members.last.email
    assert_select "td", text: @members.first.email, count: 0
  end

  test "non-admin cannot reach broadcasts" do
    reset!
    sign_in_as create_user
    get admin_broadcasts_path
    assert_redirected_to root_path
  end
end
