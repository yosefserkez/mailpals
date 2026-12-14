require "test_helper"

class IssuesAndAnswersTest < ActionDispatch::IntegrationTest
  # PNG magic bytes, so Active Storage identifies the upload as image/png.
  PNG_BYTES = "\x89PNG\r\n\x1A\n".b + ("\0" * 32)

  setup do
    @alice = users(:alice)
    @bob = users(:bob)
    @club = create_club(owner: @alice, title: "Alice's Club")
    @alice_member = @club.membership(@alice)
    @bob_member = add_member(@club, @bob)
    @issue = current_issue_for(@club)
    @question = question_for(@issue)
  end

  test "issues index" do
    sign_in_as @bob
    get club_issues_path(@club)
    assert_response :success
    assert_select "##{ActionView::RecordIdentifier.dom_id(@issue)}" do
      assert_select "h2", @issue.title
      assert_select "a[href=?]", club_issue_new_reply_path(@club, @issue), text: "Answer now"
    end
    assert_select "nav a[href=?]", club_members_path(@club)
  end

  test "issues index is not allowed for an outsider" do
    sign_in_as users(:carol)
    get club_issues_path(@club)
    assert_redirected_to root_path
  end

  test "issue show lists answers" do
    create_answer(@bob_member, @question, content: "Bob's big week")
    sign_in_as @alice
    get club_issue_path(@club, @issue)
    assert_response :success
    assert_select "h1", "Alice's Club"
    assert_select "[data-masthead] h1", "Alice's Club"
    # No breadcrumb: the club's name is the way up, the logo the way home.
    assert_select "[data-masthead] h1 a[href=?]", club_issues_path(@club)
    assert_select "nav[aria-label=Breadcrumb]", count: 0
    assert_select "h2", @question.prompt
    assert_select "[data-answer-words]", /Bob's big week/
    assert_select "[data-comment-thread] button", "Reply"
    assert_select "[data-comment]", count: 0
  end

  test "issue edit for owner" do
    sign_in_as @alice
    get edit_club_issue_path(@club, @issue)
    assert_response :success
    assert_select "#issue-questions"
    assert_select "form[action=?]", club_issue_path(@club, @issue)
  end

  test "issue update" do
    sign_in_as @alice
    new_deliver_at = @issue.deliver_at + 1.day
    patch club_issue_path(@club, @issue), params: { issue: { deliver_at: new_deliver_at } }
    assert_redirected_to edit_club_issue_path(@club, @issue)
    assert_in_delta new_deliver_at.to_i, @issue.reload.deliver_at.to_i, 60
  end

  test "new reply form" do
    sign_in_as @bob
    get club_issue_new_reply_path(@club, @issue)
    assert_response :success
    assert_select "h1", "Answering as Bob Member"
    assert_select "[data-answer-header] a[data-club-link][href=?]", club_issues_path(@club)
    assert_select "form[action=?]", club_issue_answers_path(@club, @issue) do
      assert_select "textarea[name=?]", "answers[#{@question.id}][content]"
    end
  end

  test "edit reply form" do
    create_answer(@bob_member, @question, content: "First draft")
    sign_in_as @bob
    get club_issue_edit_reply_path(@club, @issue)
    assert_response :success
    assert_select "textarea[name=?]", "answers[#{@question.id}][content]", text: /First draft/
  end

  test "post reply creates answers" do
    sign_in_as @bob
    assert_difference "Answer.count", 1 do
      post club_issue_reply_path(@club, @issue), params: { answers: { @question.id => { content: "Great week" } } }
    end
    assert_redirected_to club_issues_url(@club)
    assert_equal "Great week", Answer.find_by(member: @bob_member, issue_question: @question).content
  end

  test "post reply updates an existing answer" do
    answer = create_answer(@bob_member, @question, content: "v1")
    sign_in_as @bob
    assert_no_difference "Answer.count" do
      post club_issue_answers_path(@club, @issue), params: { answers: { @question.id => { content: "v2" } } }
    end
    assert_equal "v2", answer.reload.content
  end

  test "post reply to an existing answer after delivery is rejected" do
    answer = create_answer(@bob_member, @question, content: "v1")
    @issue.update_column(:sent_at, Time.current)
    sign_in_as @bob
    post club_issue_reply_path(@club, @issue), params: { answers: { @question.id => { content: "late" } } }
    assert_redirected_to club_issue_path(@club, @issue)
    assert_equal "This issue already went out, so its answers are final.", flash[:alert]
    assert_equal "v1", answer.reload.content
  end

  test "a first answer to a sent issue is refused" do
    @issue.update_column(:sent_at, Time.current)
    sign_in_as @bob
    assert_no_difference "Answer.count" do
      post club_issue_reply_path(@club, @issue), params: { answers: { @question.id => { content: "late" } } }
    end
    assert_redirected_to club_issue_path(@club, @issue)
  end

  test "the answer form for a sent issue goes back to the issue" do
    create_answer(@bob_member, @question, content: "v1")
    @issue.update_column(:sent_at, Time.current)
    sign_in_as @bob
    get club_issue_edit_reply_path(@club, @issue)
    assert_redirected_to club_issue_path(@club, @issue)
    get club_issue_new_reply_path(@club, @issue)
    assert_redirected_to club_issue_path(@club, @issue)
  end

  test "deleting answers to a sent issue is refused" do
    create_answer(@bob_member, @question, content: "v1")
    @issue.update_column(:sent_at, Time.current)
    sign_in_as @bob
    assert_no_difference "Answer.count" do
      delete club_issue_answer_path(@club, @issue, @bob_member.answers.first)
    end
    assert_redirected_to club_issue_path(@club, @issue)
  end

  test "a sent issue's card offers no answer edits" do
    create_answer(@bob_member, @question, content: "v1")
    @issue.update_column(:sent_at, Time.current)
    sign_in_as @bob
    get club_issues_path(@club)
    assert_select "a[href=?]", club_issue_new_reply_path(@club, @issue), count: 0
    assert_select "a[href=?]", club_issue_edit_reply_path(@club, @issue), count: 0
  end

  test "answer show page" do
    answer = create_answer(@bob_member, @question)
    sign_in_as @alice
    get club_issue_answer_path(@club, @issue, answer)
    assert_response :success
    assert_select "h1", @question.prompt
    assert_select "form[action=?]", club_issue_answer_comments_path(@club, @issue, answer)
  end

  test "post comment notifies the answer author" do
    answer = create_answer(@bob_member, @question)
    sign_in_as @alice
    assert_difference "Comment.count", 1 do
      assert_enqueued_emails 1 do
        post club_issue_answer_comments_path(@club, @issue, answer), params: { comment: { content: "Love it" } }
      end
    end
    assert_redirected_to club_issue_answer_path(@club, @issue, answer)
    assert_equal @alice_member, Comment.last.member
  end

  test "post comment via turbo stream" do
    answer = create_answer(@bob_member, @question)
    sign_in_as @alice
    post club_issue_answer_comments_path(@club, @issue, answer), params: { comment: { content: "Streamed" } }, as: :turbo_stream
    assert_response :success
    assert_select "turbo-stream[action=replace][target=?]", "comment-thread-#{answer.id}"
    assert_includes response.body, "Streamed"
    assert_match(/<details[^>]*open/, response.body, "the thread opens to show the new reply")
  end

  test "own comment does not send a notification" do
    answer = create_answer(@bob_member, @question)
    sign_in_as @bob
    assert_no_enqueued_emails do
      post club_issue_answer_comments_path(@club, @issue, answer), params: { comment: { content: "Me again" } }
    end
  end

  test "deliver issue sends emails to active members" do
    sign_in_as @alice
    assert_enqueued_emails 2 do
      post club_issue_deliver_path(@club, @issue)
    end
    assert_redirected_to club_issue_path(@club, @issue)
    assert @issue.reload.sent?
  end

  test "reply to another club's question is rejected" do
    other_club = create_club(owner: users(:carol), title: "Carol's Club")
    other_question = question_for(current_issue_for(other_club))
    sign_in_as @bob
    assert_no_difference "Answer.count" do
      post club_issue_reply_path(@club, @issue), params: { answers: { other_question.id => { content: "Sneaky" } } }
    end
    assert_response :not_found
  end

  test "member deletes a photo from their own answer" do
    photo = photo_answer_for(@bob_member).images.first
    sign_in_as @bob
    post club_issue_reply_path(@club, @issue), params: { answers: { @question.id => { content: "Hi" } }, photo_ids_to_delete: [ photo.id ] }
    assert_redirected_to club_issues_url(@club)
    assert_not ActiveStorage::Attachment.exists?(photo.id)
  end

  test "member can't delete another member's photo" do
    photo = photo_answer_for(@alice_member).images.first
    sign_in_as @bob
    post club_issue_reply_path(@club, @issue), params: { answers: { @question.id => { content: "Hi" } }, photo_ids_to_delete: [ photo.id, photo.blob_id ] }
    assert_redirected_to club_issues_url(@club)
    assert ActiveStorage::Attachment.exists?(photo.id)
    assert ActiveStorage::Blob.exists?(photo.blob_id)
  end

  test "reply with a non-image upload is rejected" do
    photo_question = @issue.issue_questions.find_by!(section: "photo_wall")
    file = Rack::Test::UploadedFile.new(StringIO.new("#!/bin/sh\necho hi\n"), "text/plain", original_filename: "evil.txt")
    sign_in_as @bob
    assert_no_difference "ActiveStorage::Attachment.count" do
      post club_issue_reply_path(@club, @issue), params: { answers: { photo_question.id => { content: "", images: [ file ] } } }
    end
    assert_response :unprocessable_entity
    assert_match "must be JPEG, PNG, WebP, GIF or HEIC files", response.body
  end

  test "reply with a photo attaches it" do
    photo_question = @issue.issue_questions.find_by!(section: "photo_wall")
    file = Rack::Test::UploadedFile.new(StringIO.new(PNG_BYTES), "image/png", original_filename: "photo.png")
    sign_in_as @bob
    assert_difference "ActiveStorage::Attachment.count", 1 do
      post club_issue_reply_path(@club, @issue), params: { answers: { photo_question.id => { content: "", images: [ file ] } } }
    end
    assert_redirected_to club_issues_url(@club)
  end


  test "each photo question has its own picker" do
    photo_question = @issue.issue_questions.find_by!(section: "photo_wall")
    sign_in_as @bob
    get club_issue_new_reply_path(@club, @issue)
    assert_response :success
    input_id = "answer_photos_#{photo_question.id}"
    assert_select "input[type=file][id=?]", input_id, count: 1
    assert_select "label[for=?]", input_id
    assert_select "input[type=file][name]", count: 1 # the hidden carrier input, not the picker, is named
  end

  test "each saved photo has its own remove switch on the edit form" do
    answer = photo_answer_for(@bob_member)
    answer.images.attach(io: StringIO.new(PNG_BYTES), filename: "two.png", content_type: "image/png")
    sign_in_as @bob
    get club_issue_edit_reply_path(@club, @issue)
    assert_response :success
    answer.images.each do |photo|
      assert_select "input[type=checkbox][name='photo_ids_to_delete[]'][value=?]", photo.id.to_s, count: 1
      assert_select "label[for=?]", "remove_photo_#{photo.id}"
    end
  end

  test "a rejected save keeps the words the member typed" do
    photo_question = @issue.issue_questions.find_by!(section: "photo_wall")
    file = Rack::Test::UploadedFile.new(StringIO.new("just text"), "text/plain", original_filename: "notes.txt")
    sign_in_as @bob
    post club_issue_reply_path(@club, @issue), params: { answers: { @question.id => { content: "Keep me please" }, photo_question.id => { images: [ file ] } } }
    assert_response :unprocessable_entity
    assert_select "textarea", text: "Keep me please"
    assert_select "#answer_errors_#{photo_question.id}", text: /must be JPEG, PNG, WebP, GIF or HEIC files/
  end

  test "a photo answer names its sender once, above the photos, and each photo its caption" do
    answer = photo_answer_for(@bob_member)
    answer.images.attach(io: StringIO.new(PNG_BYTES), filename: "two.png", content_type: "image/png")
    first, second = answer.images_attachments.order(:id).to_a
    answer.update!(photo_captions: { first.blob_id.to_s => "Beach day" })
    sign_in_as @bob
    get club_issue_path(@club, @issue)
    assert_response :success
    assert_select "#answer-#{answer.id} img", count: 2
    assert_select "#answer-#{answer.id} [data-photo-sender]", count: 1, text: @bob_member.display_name
    assert_select "#answer-#{answer.id} figcaption", count: 1, text: "Beach day"
    assert_select "#answer-#{answer.id} button[data-photo-caption=?]", @bob_member.display_name, count: 2
    assert_equal 1, response.body.scan("Beach day").size - css_select("[data-photo-text='Beach day']").size
  end

  test "deliver refuses to send an issue twice" do
    sign_in_as @alice
    post club_issue_deliver_path(@club, @issue)
    assert_no_enqueued_emails do
      post club_issue_deliver_path(@club, @issue)
    end
    assert_redirected_to club_issue_path(@club, @issue)
    assert_equal "This issue was already sent. It can't be sent again.", flash[:alert]
  end

  test "deliver refuses for an inactive club" do
    @club.update_column(:active, false)
    sign_in_as @alice
    assert_no_enqueued_emails do
      post club_issue_deliver_path(@club, @issue)
    end
    assert_not @issue.reload.sent?
  end


  test "pending invitee can't read club issues" do
    carol = users(:carol)
    add_member(@club, carol, active: false)
    sign_in_as carol
    get club_issues_path(@club)
    assert_redirected_to root_path
    get club_issue_path(@club, @issue)
    assert_redirected_to root_path
  end

  test "comment through another club's URL is rejected" do
    answer = create_answer(@alice_member, @question, content: "Hi")
    carol = users(:carol)
    carol_club = create_club(owner: carol, title: "Carol's Club")
    sign_in_as carol
    assert_no_difference "Comment.count" do
      post club_issue_answer_comments_path(carol_club, current_issue_for(carol_club), answer), params: { comment: { content: "Spam" } }
    end
    assert_response :not_found
  end

  test "outsider can't comment on a club's answer" do
    answer = create_answer(@alice_member, @question, content: "Hi")
    sign_in_as users(:carol)
    assert_no_difference "Comment.count" do
      post club_issue_answer_comments_path(@club, @issue, answer), params: { comment: { content: "Spam" } }
    end
    assert_redirected_to root_path
  end

  test "plain member can't open the new issue form" do
    sign_in_as @bob
    get new_club_issue_path(@club)
    assert_redirected_to root_path
  end

  private

  def photo_answer_for(member)
    photo_question = @issue.issue_questions.find_by!(section: "photo_wall")
    answer = create_answer(member, photo_question, content: "")
    answer.images.attach(io: StringIO.new(PNG_BYTES), filename: "photo.png", content_type: "image/png")
    answer
  end
end
