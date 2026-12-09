require "test_helper"

class InviteAbuseMonitorTest < ActiveSupport::TestCase
  admin_emails "admin@example.com"

  setup do
    @alice = users(:alice)
    @alice.update_column(:created_at, 30.days.ago)
    @club = create_club(owner: @alice)
  end

  def invite(n, club: @club)
    n.times do |i|
      member = MemberInvitation.create(club: club, inviter: @alice, email: "spam#{SecureRandom.hex(3)}#{i}@example.com",
                                       display_name: "Pal #{i}", role: "member")
      assert member.persisted?, member.errors.full_messages.to_sentence
    end
  end

  def admin_alerts
    enqueued_jobs.select { |job| job[:args].first == "AdminMailer" }
  end

  test "alerts the admin once when one inviter goes over the threshold" do
    invite(InviteLimits::ALERT_THRESHOLD)
    assert_empty admin_alerts

    log = StringIO.new
    original_logger = Rails.logger
    Rails.logger = ActiveSupport::Logger.new(log)
    begin
      invite(1)
    ensure
      Rails.logger = original_logger
    end
    assert_match "[invite_abuse] User ##{@alice.id} sent 16 invites", log.string
    assert_match "[invite_abuse] Club ##{@club.id} sent 16 invites", log.string

    # One invite over the threshold trips both the inviter and the club alert.
    assert_equal 2, admin_alerts.size

    # Further invites in the same hour don't send more alerts.
    invite(1)
    assert_equal 2, admin_alerts.size

    perform_enqueued_jobs
    assert_equal 2, ActionMailer::Base.deliveries.count { |m| m.to == [ "admin@example.com" ] }
  end

  test "alert email goes to the ADMIN_EMAILS admins" do
    message = AdminMailer.invite_abuse_alert(subject_type: "Club", subject_id: @club.id, count: 16,
                                             details: { club_title: @club.title }).deliver_now
    assert_equal [ "admin@example.com" ], message.to
    assert_match "Club ##{@club.id} sent 16 invites", message.subject
    assert_match "club_title: Book Club", message.body.to_s
  end
end
