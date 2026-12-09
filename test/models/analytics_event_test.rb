require "test_helper"

class AnalyticsEventTest < ActiveSupport::TestCase
  include StubHelpers

  setup do
    @club = create_club
    @member = @club.members.first
    @issue = current_issue_for(@club)
  end

  test "record writes one row and fills the club from the member" do
    assert_difference -> { AnalyticsEvent.count }, 1 do
      AnalyticsEvent.record("answer_link_opened", member: @member, issue: @issue)
    end

    event = AnalyticsEvent.last
    assert_equal "answer_link_opened", event.name
    assert_equal @member.id, event.member_id
    assert_equal @issue.id, event.issue_id
    assert_equal @club.id, event.club_id
  end

  test "record fills the club from the issue when no member is given" do
    AnalyticsEvent.record("answer_sign_in_wall", issue: @issue)
    assert_equal @club.id, AnalyticsEvent.last.club_id
  end

  test "an unknown event name raises so typos fail fast" do
    assert_raises(ArgumentError) { AnalyticsEvent.record("answer_link_opend", member: @member) }
  end

  test "a failed insert does not raise and is reported" do
    reported = []
    failing = ->(*) { raise ActiveRecord::StatementInvalid, "disk full" }
    stub_method(Rails.error, :report, ->(error, **) { reported << error }) do
      stub_method(AnalyticsEvent, :create!, failing) do
        assert_nil AnalyticsEvent.record("answer_link_opened", member: @member)
      end
    end
    assert_equal 1, reported.size
  end
end
