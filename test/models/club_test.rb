require "test_helper"

class ClubTest < ActiveSupport::TestCase
  setup do
    @alice = users(:alice)
  end

  test "new club gets defaults and an invite code" do
    club = Club.new(title: "Defaults")
    assert club.active
    assert_equal 14, club.delivery_frequency
    assert_equal 8, club.delivery_time
    assert_equal 1, club.default_number_questions
    assert_equal "base", club.theme
    assert_equal Club.sections.map(&:to_s), club.sections
    assert_match(/\A\h{24}\z/, club.invite_code)
  end

  test "new club can start inactive" do
    assert_not Club.new(title: "Paused", active: false).active
    club = create_club(owner: @alice, active: false)
    assert club.reload.inactive?
    assert_equal 0, club.issues.count
  end

  test "validates theme, title and question count" do
    club = Club.new(title: "", theme: "neon", default_number_questions: 5)
    assert_not club.valid?
    assert club.errors.of_kind?(:title, :blank)
    assert club.errors.of_kind?(:theme, :inclusion)
    assert club.errors.of_kind?(:default_number_questions, :less_than)
  end

  test "blocky theme has a stylesheet but is not a valid choice" do
    assert_not_includes Club::THEMES, "blocky"
    assert Rails.root.join("app/assets/stylesheets/themes/blocky.css").exist?
  end

  test "creating an active club generates a current and a next issue" do
    club = create_club(owner: @alice)
    assert_equal 2, club.issues.count
    current, upcoming = club.issues.order(:deliver_at).to_a

    assert current.in_progress?
    assert_equal current.deliver_at, upcoming.open_at
    assert current.deliver_at.future?
    assert_equal 8, current.deliver_at.in_time_zone(club.timezone).hour

    # One generated question plus one entry for every other section.
    assert_equal 1, current.questions.count
    assert_equal Club.sections.size - 1, current.issue_questions.sections.count
  end

  test "ownership helpers" do
    club = create_club(owner: @alice)
    add_member(club, users(:bob))
    assert club.is_owner?(@alice)
    assert club.can_manage?(@alice)
    assert_not club.can_manage?(users(:bob))
    assert club.is_member?(users(:bob))
    assert_not club.is_member?(users(:carol))
    assert_equal "Alice Owner", club.owner_name
  end

  test "changing sections updates unsent issues" do
    club = create_club(owner: @alice)
    club.update!(sections: %w[questions photo_wall])
    club.issues.unsent.each { |issue| assert_equal %w[questions photo_wall], issue.sections }
  end

  test "deactivating removes unsent issues and reactivating regenerates them" do
    club = create_club(owner: @alice)
    club.update!(active: false)
    assert_equal 0, club.issues.unsent.count

    club.update!(active: true)
    assert_equal 2, club.issues.unsent.count
  end

  test "analytics scopes" do
    club = create_club(owner: @alice, title: "Zeta")
    create_club(owner: @alice, title: "Alpha")
    assert_equal %w[Alpha Zeta], Club.by_title.map(&:title)
    assert_equal 1, Club.with_member_count.find(club.id).member_count
    assert Club.with_next_delivery.find(club.id).next_delivery.present?
    assert_equal 2, Club.by_next_delivery(:desc).to_a.size
  end

  test "a new club starts with no countdown and no pause reason" do
    club = create_club(owner: @alice)
    assert_equal 0, club.empty_issue_count
    assert_nil club.first_empty_issue_at
    assert_nil club.pause_reason
  end

  test "pausing with no reason records an owner pause" do
    club = create_club(owner: @alice)
    freeze_time do
      club.update!(active: false)
      assert_equal "owner", club.reload.pause_reason
      assert_equal Time.current, club.paused_at
    end
  end

  test "an inactivity pause keeps its reason" do
    club = create_club(owner: @alice)
    club.pause_for_inactivity!
    assert_equal "inactivity", club.reload.pause_reason
    assert club.paused_for_inactivity?
    assert_equal 0, club.issues.unsent.count
  end

  test "an inactive club with no stored reason reads as an owner pause" do
    club = create_club(owner: @alice)
    club.update_columns(active: false, paused_reason: nil)
    assert_equal "owner", club.reload.pause_reason
    assert_not club.paused_for_inactivity?
  end

  test "winding_down lists active clubs with empty issues" do
    quiet = create_club(owner: @alice, title: "Quiet")
    quiet.update_columns(empty_issue_count: 1, first_empty_issue_at: 1.week.ago)
    napping = create_club(owner: @alice, title: "Napping")
    napping.update_columns(active: false, paused_reason: "inactivity", empty_issue_count: 3)
    busy = create_club(owner: @alice, title: "Busy")

    assert_includes Club.winding_down, quiet
    assert_not_includes Club.winding_down, napping
    assert_not_includes Club.winding_down, busy
    assert quiet.winding_down?
    assert_not napping.winding_down?
    assert_not busy.winding_down?
  end

  test "paused_for filters paused clubs by reason and reads nil as owner" do
    owner = create_club(owner: @alice, title: "Owner")
    owner.update!(active: false)
    legacy = create_club(owner: @alice, title: "Legacy")
    legacy.update_columns(active: false, paused_reason: nil)
    admin = create_club(owner: @alice, title: "Admin")
    admin.active = false
    admin.suspend_by_admin
    admin.save!
    napping = create_club(owner: @alice, title: "Napping")
    napping.pause_for_inactivity!
    active = create_club(owner: @alice, title: "Active")

    assert_equal [ owner, legacy ].sort_by(&:id), Club.paused_for("owner").order(:id).to_a
    assert_equal [ admin ], Club.paused_for("admin").to_a
    assert_equal [ napping ], Club.paused_for("inactivity").to_a
    assert_not_includes Club.paused_for("owner"), active
  end

  test "activating clears the pause and the countdown" do
    club = create_club(owner: @alice)
    club.update_columns(empty_issue_count: 2, first_empty_issue_at: 1.week.ago)
    club.pause_for_inactivity!
    club.update!(active: true)
    club.reload
    assert_nil club.pause_reason
    assert_nil club.paused_at
    assert_equal 0, club.empty_issue_count
    assert_nil club.first_empty_issue_at
    assert_equal 2, club.issues.unsent.count
  end

  test "a schedule change resets the countdown" do
    club = create_club(owner: @alice)
    club.update_columns(empty_issue_count: 2, first_empty_issue_at: 1.week.ago)
    club.update!(delivery_frequency: 28)
    assert_equal 0, club.reload.empty_issue_count
    assert_nil club.first_empty_issue_at
  end
end
