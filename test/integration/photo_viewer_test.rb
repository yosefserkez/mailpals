require "test_helper"

# Photos on the web open in the photo viewer. On the issue page several photos sit in a
# row that scrolls sideways, sized before they load. A tap on a photo never navigates.
class PhotoViewerTest < ActionDispatch::IntegrationTest
  PNG_BYTES = "\x89PNG\r\n\x1A\n".b + ("\0" * 32)

  setup do
    @alice = users(:alice)
    @bob = users(:bob)
    @club = create_club(owner: @alice, title: "Alice's Club")
    @bob_member = add_member(@club, @bob)
    @issue = current_issue_for(@club)
    @question = @issue.issue_questions.find_by!(section: "photo_wall")
  end

  def photo_answer(count, sizes: [])
    answer = Answer.create!(member: @bob_member, issue_question: @question, content: "")
    count.times { |i| answer.images.attach(io: StringIO.new(PNG_BYTES), filename: "photo#{i}.png", content_type: "image/png") }
    answer.images.each_with_index do |image, i|
      width, height = sizes[i]
      image.blob.update!(metadata: image.blob.metadata.merge("width" => width, "height" => height)) if width
    end
    answer
  end

  test "every page has the photo viewer" do
    sign_in_as @bob
    get clubs_path
    assert_select "body[data-controller~=photo-viewer] dialog[data-photo-viewer-target=dialog]"
  end

  test "several photos sit in a sideways row, each sized before it loads" do
    photo_answer(2, sizes: [ [ 3200, 2400 ], [ 900, 1600 ] ])
    sign_in_as @bob
    get club_issue_path(@club, @issue)
    assert_select "[data-photo-gallery] [data-photo-strip] button[data-action='photo-viewer#open']", count: 2
    assert_select "[data-photo-strip] img[width='1600'][height='1200']"
    assert_select "[data-photo-strip] img[width='900'][height='1600']"
    assert_select "[data-photo-strip] button[data-photo-caption=?]", @bob_member.display_name, count: 2
  end

  test "one photo is full width, and a photo with no known size is square" do
    photo_answer(1)
    sign_in_as @bob
    get club_issue_path(@club, @issue)
    assert_select "[data-photo-strip]", count: 0
    assert_select "button[data-action='photo-viewer#open'] img.aspect-square", count: 1
  end

  test "the email stacks its photos and has nothing to tap" do
    photo_answer(2, sizes: [ [ 3200, 2400 ], [ 900, 1600 ] ])
    @issue.issue_questions.first.then { |question| create_answer(@bob_member, question) }
    message = IssueMailer.deliver_issue(@bob_member, @issue).tap(&:deliver_now)
    html = message.html_part.body.to_s
    assert_no_match "photo-viewer", html
    assert_no_match "data-photo-strip", html
    assert_match "Photo from #{@bob_member.display_name}", html
  end

  test "the answer form's photos open in the viewer, and ✕ still removes them" do
    photo_answer(1)
    sign_in_as @bob
    get club_issue_new_reply_path(@club, @issue)
    assert_select "[data-photo-upload-target=list][data-photo-gallery] [data-photo-upload-target=saved] button[data-action='photo-viewer#open']", count: 1
    assert_select "[data-photo-upload-target=saved] label[title=Remove]", count: 1
    assert_select "template[data-photo-upload-target=template]", count: 1
  end
end
