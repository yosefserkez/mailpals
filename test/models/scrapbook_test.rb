require "test_helper"

class ScrapbookTest < ActiveSupport::TestCase
  PNG_BYTES = "\x89PNG\r\n\x1A\n".b + ("\0" * 32)

  setup do
    @club = create_club(owner: users(:alice))
    @alice = @club.membership(users(:alice))
    @bob = add_member(@club, users(:bob))
    @carol = add_member(@club, users(:carol))
    @first, @second = @club.issues.order(:deliver_at).first(2)
  end

  test "only real answers in sent issues count" do
    answer(@bob, @first, "Sent and real")
    answer(@carol, @first, "  ")
    send_issue(@first, 2.days.ago)
    answer(@bob, @second, "Not sent yet")

    contents = Scrapbook.new(@club, @alice).answers.map(&:content)
    assert_equal [ "Sent and real" ], contents
  end

  test "a hidden member's answers and photos stay hidden" do
    answer(@bob, @first, "From Bob")
    photo(@bob, @first)
    send_issue(@first, 2.days.ago)
    HiddenMember.create!(hider: @carol, hidden: @bob)

    scrapbook = Scrapbook.new(@club, @carol)
    assert_empty scrapbook.answers
    assert_empty scrapbook.photos
    assert_empty scrapbook.records
  end

  test "sections the issue had turned off don't count" do
    answer(@bob, @first, "Kept")
    send_issue(@first, 2.days.ago)
    @first.update_column(:sections, [ "photo_wall" ])

    assert_empty Scrapbook.new(@club, @alice).answers
  end

  test "records name the leaders and share ties" do
    answer(@bob, @first, "Bob one")
    answer(@carol, @first, "Carol one")
    photo(@carol, @first)
    send_issue(@first, 3.days.ago)
    answer(@bob, @second, "Bob two")
    send_issue(@second, 1.day.ago)

    records = Scrapbook.new(@club, @alice).records.index_by(&:key)
    assert_equal [ @bob, @carol ], records[:answers].members, "a photo is an answer too, so it's a tie"
    assert_equal "2 answers", records[:answers].summary
    assert_equal [ @bob ], records[:issues].members
    assert_equal [ @carol ], records[:photos].members
    assert_equal "1 photo", records[:photos].summary
    assert_equal [ @bob ], records[:streak].members
    assert_equal "2 in a row", records[:streak].summary
  end

  test "an issue nobody answered doesn't break a streak" do
    answer(@bob, @first, "Before the quiet one")
    send_issue(@first, 3.days.ago)
    send_issue(@second, 1.day.ago)
    third = @club.generate_issue(Time.current, 1.week.from_now)
    answer(@bob, third, "After it")
    send_issue(third, 1.hour.ago)

    assert_equal 2, Scrapbook.new(@club, @alice).records.find { |r| r.key == :streak }.count
  end

  test "members who left hold no records" do
    answer(@bob, @first, "Bob was here")
    send_issue(@first, 2.days.ago)
    @bob.update_column(:activated_at, nil)

    assert_empty Scrapbook.new(@club, @alice).records
  end

  test "mine is the viewer's own numbers" do
    answer(@alice, @first, "Mine")
    send_issue(@first, 2.days.ago)

    assert_equal({ answers: 1, photos: 0, streak: 1 }, Scrapbook.new(@club, @alice).mine)
    assert_nil Scrapbook.new(@club, @bob).mine
  end


  test "a cover collage shows everyone's first photo before anyone's second" do
    bob = photo(@bob, @first)
    3.times { |i| bob.images.attach(io: StringIO.new(PNG_BYTES), filename: "bob#{i}.png", content_type: "image/png") }
    bob_order = bob.images.ids.reverse
    bob.update_column(:photo_order, bob.images.order(:id).map(&:blob_id).reverse)
    carol = photo(@carol, @first)
    alice = photo(@alice, @first)
    send_issue(@first, 2.days.ago)

    collages = 20.times.map { Scrapbook.new(@club, @alice).cover_collages.fetch(@first.id).map(&:id) }
    expected = [ *carol.images.ids, *alice.images.ids, *bob_order.first(2) ].sort
    assert collages.all? { |ids| ids.sort == expected }, "each one's first, then Bob's second, in his order"
    assert collages.all? { |ids| ids.last == bob_order.second }, "seconds come after every first"
    assert collages.map { |ids| ids.first(3) }.uniq.size > 1, "people in a random order"
    assert_nil Scrapbook.new(@club, @alice).cover_collages[@second.id]

    # Six photos, four on the cover: the other two peek out behind its last one.
    scrapbook = Scrapbook.new(@club, @alice)
    stack = scrapbook.cover_stacks.fetch(@first.id)
    assert_equal 2, stack.size
    assert_empty stack.map(&:id) & scrapbook.cover_collages.fetch(@first.id).map(&:id)
    assert_equal bob.images.ids.sort, (scrapbook.cover_collages.fetch(@first.id) + stack).map(&:id).select { |id| bob.images.ids.include?(id) }.sort
    assert_nil scrapbook.cover_stacks[@second.id]
  end

  test "a glimpse quotes one written answer of each issue, cut short" do
    answer(@bob, @first, "Bob's answer")
    answer(@carol, @first, "Carol " + ("word " * 60))
    photo(@bob, @first)
    send_issue(@first, 2.days.ago)
    answer(@bob, @second, "Not sent yet")

    glimpses = 10.times.map { Scrapbook.new(@club, @alice).glimpses.fetch(@first.id) }
    assert_equal [ "Bob", "Carol" ].sort, glimpses.map(&:name).uniq.sort.map { |name| name.split.first }
    assert glimpses.all? { |glimpse| glimpse.prompt.present? && glimpse.excerpt.length <= Scrapbook::GLIMPSE_LENGTH }
    assert_nil Scrapbook.new(@club, @alice).glimpses[@second.id]
  end

  test "a glimpse leaves out members the viewer can't see" do
    answer(@bob, @first, "Hidden")
    send_issue(@first, 2.days.ago)
    HiddenMember.create!(hider: @carol, hidden: @bob)
    assert_empty Scrapbook.new(@club, @carol).glimpses
  end

  def answer(member, issue, content)
    create_answer(member, question_for(issue), content: content)
  end

  def photo(member, issue)
    question = issue.issue_questions.find_by!(section: "photo_wall")
    answer = Answer.create!(member: member, issue_question: question, content: "")
    answer.images.attach(io: StringIO.new(PNG_BYTES), filename: "photo.png", content_type: "image/png")
    answer
  end

  def send_issue(issue, at)
    issue.update_column(:sent_at, at)
  end
end
