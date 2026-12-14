require "test_helper"

# The order of an answer's photos: moved in the answer form (long press and drag), sent as
# blob ids, autosaved with the draft and kept on the answer (photo_order).
class PhotoOrderTest < ActionDispatch::IntegrationTest
  PNG_BYTES = "\x89PNG\r\n\x1A\n".b + ("\0" * 32)

  setup do
    @club = create_club(owner: users(:alice))
    @bob = add_member(@club, users(:bob))
    @issue = current_issue_for(@club)
    @question = @issue.issue_questions.find_by!(section: "photo_wall")
    sign_in_as users(:bob)
  end

  def upload
    post club_issue_reply_photos_path(@club, @issue), params: { question_id: @question.id,
      photo: Rack::Test::UploadedFile.new(StringIO.new(PNG_BYTES), "image/png", original_filename: "p.png") }
    assert_response :created
    response.parsed_body["blob_id"].to_s
  end

  def ordered(*blob_ids)
    { answers: { @question.id => { content: "", order: blob_ids } } }
  end

  def draft
    AnswerDraft.find_by(member: @bob, issue_question: @question)
  end

  test "a new order autosaves with the draft, shows in the form and goes out on save" do
    first, second, third = 3.times.map { upload }
    patch club_issue_reply_draft_path(@club, @issue), params: ordered(third, first, second)
    assert_equal [ third, first, second ], draft.photo_order

    get club_issue_new_reply_path(@club, @issue)
    assert_equal [ third, first, second ], css_select("input[name='answers[#{@question.id}][order][]']").map { |input| input["value"] }

    post club_issue_reply_path(@club, @issue), params: ordered(third, first, second)
    answer = Answer.find_by!(member: @bob, issue_question: @question)
    assert_equal [ third, first, second ], answer.ordered_images.map { |image| image.blob_id.to_s }

    get club_issue_path(@club, @issue)
    shown = css_select("[data-photo-strip] button[data-photo-src]").map { |button| button["data-photo-src"] }
    assert_equal 3, shown.size
    assert_equal answer.ordered_images.map { |image| image.blob.filename.to_s }.size, shown.size
  end

  test "the order the form starts with is no draft" do
    first, second = 2.times.map { upload }
    post club_issue_reply_path(@club, @issue), params: ordered(first, second)
    assert_nil draft

    patch club_issue_reply_draft_path(@club, @issue), params: ordered(first, second)
    assert_nil draft, "an unchanged order is no draft"

    patch club_issue_reply_draft_path(@club, @issue), params: ordered(second, first)
    assert_equal [ second, first ], draft.photo_order
  end

  test "a removed photo leaves the order, and new photos go after" do
    first, second = 2.times.map { upload }
    post club_issue_reply_path(@club, @issue), params: ordered(second, first)
    answer = Answer.find_by!(member: @bob, issue_question: @question)

    removed = answer.images_attachments.find_by!(blob_id: second)
    post club_issue_reply_path(@club, @issue), params: ordered(second, first).merge(photo_ids_to_delete: [ removed.id ])
    assert_equal [ first ], answer.reload.photo_order

    third = upload
    post club_issue_reply_path(@club, @issue), params: { answers: { @question.id => { content: "" } } }
    assert_equal [ first, third ], answer.reload.ordered_images.map { |image| image.blob_id.to_s }
  end

  test "Answer.order_photos puts unlisted photos last, oldest first" do
    first, second, third = 3.times.map { upload }
    post club_issue_reply_path(@club, @issue), params: { answers: { @question.id => { content: "" } } }
    answer = Answer.find_by!(member: @bob, issue_question: @question)
    answer.update_columns(photo_order: [ third ])
    assert_equal [ third, first, second ], answer.reload.ordered_images.map { |image| image.blob_id.to_s }
  end

  test "the add button sits outside the row, so it never scrolls away" do
    get club_issue_new_reply_path(@club, @issue)
    assert_select "[data-photo-upload-target=add]" do |add|
      assert_nil add.first.ancestors.find { |node| node.respond_to?(:[]) && node["data-photo-strip"] }
    end
    assert_select "ul[data-photo-strip][data-controller~=photo-sort]"
  end
end
