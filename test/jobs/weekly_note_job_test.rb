require "test_helper"

class WeeklyNoteJobTest < ActiveJob::TestCase
  SUNDAY_EVENING = Time.find_zone("Eastern Time (US & Canada)").local(2026, 12, 13, 18, 10)

  setup do
    travel_to SUNDAY_EVENING
    @pat = create_user(name: "Pat")
    @club = create_club(owner: create_user, title: "Book Club")
    add_member(@club, @pat)
    current_issue_for(@club).update_columns(deliver_at: 4.days.from_now)
  end

  teardown { travel_back }

  test "sends the note to members it's due for, once" do
    assert_enqueued_email_with WeeklyNoteMailer, :weekly_note, args: [ @pat ] do
      WeeklyNoteJob.perform_now
    end
    assert_equal Time.current, @pat.reload.weekly_note_sent_at

    assert_no_enqueued_emails { WeeklyNoteJob.perform_now }
  end

  test "a member we reach by push gets the nudges instead, and the note isn't marked sent" do
    subscribe_device(@pat)
    @pat.update!(app_last_opened_at: 1.day.ago)

    with_web_push do
      assert_enqueued_emails(1) { WeeklyNoteJob.perform_now } # the club's owner only
    end
    assert_nil @pat.reload.weekly_note_sent_at
    assert @club.owner.user.reload.weekly_note_sent_at
  end

  test "sends nothing outside Sunday evening" do
    travel_to SUNDAY_EVENING + 2.hours
    assert_no_enqueued_emails { WeeklyNoteJob.perform_now }
  end

  test "one user's error doesn't stop the others" do
    other = create_user(name: "Sam")
    add_member(@club, other)
    calls = 0
    original = WeeklyNote.method(:new)
    stub_method(WeeklyNote, :new, ->(user, **opts) {
      calls += 1
      raise "boom" if user == @pat
      original.call(user, **opts)
    }) do
      assert_enqueued_emails 2 do # Sam and the club's owner
        WeeklyNoteJob.perform_now
      end
    end
    assert_equal 3, calls
    assert_nil @pat.reload.weekly_note_sent_at
  end
end
