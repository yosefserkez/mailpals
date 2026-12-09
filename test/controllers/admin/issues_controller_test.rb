require "test_helper"

class Admin::IssuesControllerTest < ActionDispatch::IntegrationTest
  admin_emails "admin@example.com"

  setup do
    @admin = create_admin
    @club = create_club(title: "Book Club")
    add_member(@club)
    add_member(@club, active: false)
    @issue = @club.issues.chronological.first
    sign_in_as @admin
  end

  test "lists issues across clubs" do
    get admin_issues_path
    assert_response :success
    assert_select "td a", text: @issue.title
  end

  test "shows an issue with its questions and answers" do
    question = @issue.issue_questions.first
    Answer.create!(member: @club.owner, issue_question: question, content: "My answer")

    get admin_issue_path(@issue)
    assert_response :success
    assert_select "h1", text: /#{Regexp.escape(@issue.title)}/
    assert_match "My answer", response.body
  end

  test "delivering an unsent issue sets sent_at and enqueues mail to active members" do
    assert_enqueued_jobs 2, only: ActionMailer::MailDeliveryJob do
      assert_difference -> { AdminAction.where(action: "issue.deliver").count }, 1 do
        post deliver_admin_issue_path(@issue)
      end
    end
    assert_redirected_to admin_issue_path(@issue)
    assert @issue.reload.sent?
    assert_equal "quiet", AdminAction.where(action: "issue.deliver").last.details["outcome"], "an issue with no answers goes out as a nobody-answered note"
  end

  test "delivering a sent issue resends emails and keeps sent_at" do
    sent_at = 2.days.ago.change(usec: 0)
    @issue.update_column(:sent_at, sent_at)

    assert_enqueued_jobs 2, only: ActionMailer::MailDeliveryJob do
      assert_difference -> { AdminAction.where(action: "issue.resend").count }, 1 do
        post deliver_admin_issue_path(@issue), params: { intent: "resend" }
      end
    end
    assert_redirected_to admin_issue_path(@issue)
    assert_equal sent_at, @issue.reload.sent_at
  end

  test "a deliver click from a stale page does not resend a delivered issue" do
    @issue.update_column(:sent_at, 1.minute.ago)

    assert_no_enqueued_jobs only: ActionMailer::MailDeliveryJob do
      post deliver_admin_issue_path(@issue), params: { intent: "deliver" }
    end
    assert_redirected_to admin_issue_path(@issue)
    assert_match "already delivered", flash[:alert]
  end
end
