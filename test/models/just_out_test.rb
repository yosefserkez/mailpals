require "test_helper"

class JustOutTest < ActiveSupport::TestCase
  PNG_BYTES = "\x89PNG\r\n\x1A\n".b + ("\0" * 32)

  setup do
    @alice = users(:alice)
    @bob = users(:bob)
    @club = create_club(owner: @alice, title: "Book Club")
    @member = add_member(@club, @bob)
  end

  def send_issue(club, sent_at:, answers_from: [])
    issue = current_issue_for(club)
    question = question_for(issue)
    answers_from.each { |member| create_answer(member, question) }
    issue.update_columns(sent_at: sent_at)
    issue
  end

  test "features the newest sent issue with answers, across the member's clubs" do
    other = create_club(owner: @alice, title: "Trail Fam")
    add_member(other, @bob)
    older = send_issue(@club, sent_at: 3.days.ago, answers_from: [ @club.membership(@alice) ])
    newer = send_issue(other, sent_at: 1.day.ago, answers_from: [ other.membership(@alice) ])

    just_out = JustOut.new(@bob)
    assert_equal [ newer, older ], just_out.covers
  end

  test "leaves out an issue nobody answered: it never went out as a newsletter" do
    send_issue(@club, sent_at: 1.day.ago)
    assert_nil JustOut.new(@bob).latest
  end

  test "keeps featuring the latest issue however old, and lists others only from the last week" do
    other = create_club(owner: @alice, title: "Trail Fam")
    add_member(other, @bob)
    latest = send_issue(@club, sent_at: 30.days.ago, answers_from: [ @club.membership(@alice) ])
    send_issue(other, sent_at: 40.days.ago, answers_from: [ other.membership(@alice) ])

    just_out = JustOut.new(@bob)
    assert_equal [ latest ], just_out.covers
  end

  test "says how many answered and who, by first name" do
    issue = send_issue(@club, sent_at: 1.day.ago, answers_from: [ @club.membership(@alice), @member ])
    summary = JustOut.new(@bob).summary(issue)
    assert_equal 2, summary.answers
    assert_equal [ @club.membership(@alice).first_name, @member.first_name ].sort, summary.names.sort
  end

  test "leaves out clubs the user hasn't joined yet" do
    pending = create_club(owner: @alice, title: "Pending")
    add_member(pending, @bob, active: false)
    send_issue(pending, sent_at: 1.day.ago, answers_from: [ pending.membership(@alice) ])
    assert_nil JustOut.new(@bob).latest
  end

  test "with a club, it's that club's latest only" do
    other = create_club(owner: @alice, title: "Trail Fam")
    add_member(other, @bob)
    mine = send_issue(@club, sent_at: 3.days.ago, answers_from: [ @club.membership(@alice) ])
    send_issue(other, sent_at: 1.day.ago, answers_from: [ other.membership(@alice) ])

    just_out = JustOut.new(@bob, club: @club)
    assert_equal [ mine ], just_out.covers
  end

  test "with a club, the shelf holds its latest few newsletters, newest first" do
    sent = 4.downto(1).map do |weeks|
      issue = @club.issues.create!(title: "Week #{weeks}", open_at: (weeks + 1).weeks.ago, deliver_at: weeks.weeks.ago)
      issue.update_columns(sent_at: weeks.weeks.ago)
      create_answer(@club.membership(@alice), issue.issue_questions.first)
      issue
    end
    assert_equal sent.last(JustOut::CLUB_COVERS).reverse, JustOut.new(@bob, club: @club).covers
  end

  test "shows a random few of the issue's photos, never more than four" do
    issue = current_issue_for(@club)
    question = issue.issue_questions.find_by!(section: "photo_wall")
    answer = Answer.create!(member: @club.membership(@alice), issue_question: question, content: "")
    Answer::MAX_IMAGES.times { |i| answer.images.attach(io: StringIO.new(PNG_BYTES), filename: "photo#{i}.png", content_type: "image/png") }
    issue.update_columns(sent_at: 1.day.ago)

    samples = 10.times.map { ActiveRecord::Base.uncached { JustOut.new(@bob).summary(issue).photos.map(&:id) } }
    assert samples.all? { |ids| ids.size == JustOut::MAX_PHOTOS && (ids - answer.images.ids).empty? }
    assert samples.uniq.size > 1, "a different few each visit"
  end
end
