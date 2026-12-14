require "test_helper"

class AnswerPhotosTest < ActionDispatch::IntegrationTest
  PNG_BYTES = "\x89PNG\r\n\x1A\n".b + ("\0" * 32)

  setup do
    @club = create_club(owner: users(:alice))
    @bob = add_member(@club, users(:bob))
    @issue = current_issue_for(@club)
    @photo_question = @issue.issue_questions.find_by!(section: "photo_wall")
  end

  test "a picked photo joins the member's draft for that question" do
    sign_in_as users(:bob)
    post club_issue_reply_photos_path(@club, @issue), params: { question_id: @photo_question.id, photo: png }
    assert_response :created
    draft = AnswerDraft.find_by!(member: @bob, issue_question: @photo_question)
    assert_equal [ response.parsed_body["id"] ], draft.images_attachments.ids
    assert_equal [ @photo_question.id ], response.parsed_body["drafts"]
    assert_not Answer.exists?(member: @bob, issue_question: @photo_question)
  end

  test "the answer link adds draft photos with no sign-in" do
    post answer_link_photos_path(token: AnswerLink.token_for(@bob, @issue)), params: { question_id: @photo_question.id, photo: png }
    assert_response :created
    assert AnswerDraft.find_by!(member: @bob, issue_question: @photo_question).images.attached?
  end

  test "a dead answer link adds nothing" do
    @issue.update_column(:sent_at, Time.current)
    assert_no_difference -> { ActiveStorage::Blob.count } do
      post answer_link_photos_path(token: AnswerLink.token_for(@bob, @issue)), params: { question_id: @photo_question.id, photo: png }
    end
    assert_response :unprocessable_entity
  end

  test "an outsider can't add photos in a club" do
    sign_in_as users(:carol)
    assert_no_difference -> { ActiveStorage::Blob.count } do
      post club_issue_reply_photos_path(@club, @issue), params: { question_id: @photo_question.id, photo: png }
    end
  end

  test "a question from another issue is refused" do
    other = create_club(owner: users(:carol)).current_issue.issue_questions.find_by!(section: "photo_wall")
    sign_in_as users(:bob)
    post club_issue_reply_photos_path(@club, @issue), params: { question_id: other.id, photo: png }
    assert_response :not_found
  end

  test "a file that isn't a photo is refused with a reason" do
    sign_in_as users(:bob)
    file = Rack::Test::UploadedFile.new(StringIO.new("just text"), "text/plain", original_filename: "notes.txt")
    assert_no_difference -> { ActiveStorage::Blob.count } do
      post club_issue_reply_photos_path(@club, @issue), params: { question_id: @photo_question.id, photo: file }
    end
    assert_response :unprocessable_entity
    assert_equal "Photos #{Answer::WRONG_IMAGE_TYPE}.", response.parsed_body["error"]
  end

  test "a full answer takes no more photos" do
    answer = create_answer(@bob, @photo_question, content: "")
    Answer::MAX_IMAGES.times { answer.images.attach(io: StringIO.new(PNG_BYTES), filename: "p.png", content_type: "image/png") }
    sign_in_as users(:bob)
    assert_no_difference -> { ActiveStorage::Blob.count } do
      post club_issue_reply_photos_path(@club, @issue), params: { question_id: @photo_question.id, photo: png }
    end
    assert_response :unprocessable_entity
  end

  test "a storage failure answers 503 with a reason" do
    sign_in_as users(:bob)
    stub_method(ActiveStorage::Blob, :create_and_upload!, ->(*, **) { raise Errno::ECONNRESET }) do
      post club_issue_reply_photos_path(@club, @issue), params: { question_id: @photo_question.id, photo: png }
    end
    assert_response :service_unavailable
    assert_match "didn't upload", response.parsed_body["error"]
  end

  # The form uploads two photos at once. Both requests can find no draft yet, and the
  # second to save used to be refused, losing its photo.
  test "two photos uploading at once both join one draft" do
    sign_in_as users(:bob)
    upload = ActiveStorage::Blob.method(:create_and_upload!)
    other_request = ->(**options) {
      blob = upload.call(**options)
      AnswerDraft.create!(member: @bob, issue_question: @photo_question).images.attach(upload.call(io: StringIO.new(PNG_BYTES), filename: "a.png", content_type: "image/png"))
      blob
    }
    stub_method(ActiveStorage::Blob, :create_and_upload!, other_request) do
      post club_issue_reply_photos_path(@club, @issue), params: { question_id: @photo_question.id, photo: png }
    end
    assert_response :created
    assert_equal 2, AnswerDraft.find_by!(member: @bob, issue_question: @photo_question).images.count
  end

  test "removing the last draft photo drops the draft and its file" do
    sign_in_as users(:bob)
    post club_issue_reply_photos_path(@club, @issue), params: { question_id: @photo_question.id, photo: png }
    id = response.parsed_body["id"]

    assert_enqueued_with(job: ActiveStorage::PurgeJob) do
      delete club_issue_reply_photo_path(@club, @issue, id: id)
    end
    assert_response :success
    assert_equal [], response.parsed_body["drafts"]
    assert_empty AnswerDraft.for(@bob, @issue)
  end

  test "a member can't remove someone else's draft photo" do
    alice = @club.membership(users(:alice))
    draft = AnswerDraft.create!(member: alice, issue_question: @photo_question)
    draft.images.attach(io: StringIO.new(PNG_BYTES), filename: "a.png", content_type: "image/png")
    sign_in_as users(:bob)
    delete club_issue_reply_photo_path(@club, @issue, id: draft.images.first.id)
    assert_response :not_found
    assert draft.reload.images.attached?
  end

  private

  def png
    Rack::Test::UploadedFile.new(StringIO.new(PNG_BYTES), "image/png", original_filename: "photo.png")
  end
end
