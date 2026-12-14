require "test_helper"

# A caption on each photo: typed beside it in the answer form, autosaved with the draft,
# saved with the answer, and shown with the member's name wherever the photo shows.
class PhotoCaptionsTest < ActionDispatch::IntegrationTest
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
    response.parsed_body["blob_id"]
  end

  def captions(blob_id, text)
    { answers: { @question.id => { content: "", captions: { blob_id => text } } } }
  end

  test "a caption on a new photo autosaves with the draft and goes out on save" do
    blob_id = upload
    patch club_issue_reply_draft_path(@club, @issue), params: captions(blob_id, "  Top of   the hill ")
    draft = AnswerDraft.find_by!(member: @bob, issue_question: @question)
    assert_equal({ blob_id.to_s => "Top of the hill" }, draft.photo_captions)

    get club_issue_new_reply_path(@club, @issue)
    assert_select "input[name=?][value=?]", "answers[#{@question.id}][captions][#{blob_id}]", "Top of the hill"

    post club_issue_reply_path(@club, @issue), params: { answers: { @question.id => { content: "" } } }
    answer = Answer.find_by!(member: @bob, issue_question: @question)
    assert_equal "Top of the hill", answer.caption_for(answer.images.first)
  end

  test "a saved caption can change or clear, and a removed photo takes its caption with it" do
    blob_id = upload
    post club_issue_reply_path(@club, @issue), params: captions(blob_id, "First")
    answer = Answer.find_by!(member: @bob, issue_question: @question)
    assert_equal({ blob_id.to_s => "First" }, answer.photo_captions)

    patch club_issue_reply_draft_path(@club, @issue), params: captions(blob_id, "First")
    assert_nil AnswerDraft.find_by(member: @bob, issue_question: @question), "an unchanged caption is no draft"

    post club_issue_reply_path(@club, @issue), params: captions(blob_id, "")
    assert_equal({}, answer.reload.photo_captions)

    post club_issue_reply_path(@club, @issue), params: captions(blob_id, "Back").merge(photo_ids_to_delete: [ answer.images_attachments.first.id ])
    assert_equal({}, answer.reload.photo_captions)
  end

  test "a caption can't run long" do
    blob_id = upload
    post club_issue_reply_path(@club, @issue), params: captions(blob_id, "x" * (Answer::MAX_CAPTION + 1))
    assert_nil Answer.find_by(member: @bob, issue_question: @question)&.photo_captions&.values&.first
  end

  test "the issue page and the email name the sender once above the photos; the viewer shows both" do
    blob_id = upload
    post club_issue_reply_path(@club, @issue), params: captions(blob_id, "Top of the hill")
    get club_issue_path(@club, @issue)
    assert_select "[data-photo-sender]", text: @bob.display_name
    assert_select "figure figcaption", text: "Top of the hill"
    assert_select "#answer-#{Answer.find_by!(member: @bob, issue_question: @question).id} [data-answer-words]", count: 0, message: "no words of its own"
    assert_select "button[data-photo-caption=?][data-photo-text=?]", @bob.display_name, "Top of the hill"

    message = IssueMailer.deliver_issue(@bob, @issue).tap(&:deliver_now)
    html = Nokogiri::HTML(message.html_part.body.to_s)
    assert_equal [ @bob.display_name ], html.css("[data-photo-sender]").map { |node| node.text.strip }
    assert html.css("p").any? { |node| node.text.strip == "Top of the hill" }
  end

  test "the form shows each photo whole in a sideways row, with its caption box under it" do
    blob_id = upload
    post club_issue_reply_path(@club, @issue), params: captions(blob_id, "Hi")
    get club_issue_new_reply_path(@club, @issue)
    assert_select "[data-photo-upload-target=list][data-photo-strip] [data-photo-upload-target=saved]" do
      assert_select "img.object-contain"
      assert_select "input[type=text][value=Hi]"
    end
  end

  test "the caption box for a photo being uploaded stays off until it's stored" do
    get club_issue_new_reply_path(@club, @issue)
    assert_select "template[data-photo-upload-target=template]" do |template|
      assert_match(/data-role="caption"/, template.to_s)
      assert_match(/disabled/, template.to_s)
    end
  end

  test "a photo answer shows no words of its own, only the name above and a caption under each photo" do
    blob_id = upload
    post club_issue_reply_path(@club, @issue), params: captions(blob_id, "Mine")
    answer = Answer.find_by!(member: @bob, issue_question: @question)
    answer.update_columns(content: "Old words")
    get club_issue_path(@club, @issue)
    assert_no_match "Old words", response.body
    assert_select "figcaption", text: "Mine"
  end

  test "the migration moves an older photo answer's words to its first photo's caption" do
    require Rails.root.join("db/migrate/20261214050000_move_photo_answer_words_to_captions")
    blob_id = upload
    post club_issue_reply_path(@club, @issue), params: { answers: { @question.id => { content: "" } } }
    answer = Answer.find_by!(member: @bob, issue_question: @question)
    answer.update_columns(content: "  From the old   form ")
    ActiveRecord::Migration.suppress_messages { MovePhotoAnswerWordsToCaptions.new.up }
    assert_equal({ blob_id.to_s => "From the old form" }, answer.reload.photo_captions)
    assert_equal "  From the old   form ", answer.content, "the words stay"

    answer.update_columns(photo_captions: { blob_id.to_s => "Kept" })
    ActiveRecord::Migration.suppress_messages { MovePhotoAnswerWordsToCaptions.new.up }
    assert_equal "Kept", answer.reload.photo_captions[blob_id.to_s]
  end
end
