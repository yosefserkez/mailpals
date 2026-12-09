class Admin::IssuesController < AdminController
  include Admin::Paginatable

  before_action :set_issue, only: %i[show deliver]

  def index
    @status = params[:status] == "sent" ? "sent" : "upcoming"
    scope = Issue.includes(:club)
    scope = if @status == "sent"
      scope.where.not(sent_at: nil).order(sent_at: :desc)
    else
      scope.unsent.order(deliver_at: :asc)
    end
    @issues = paginate(scope)
  end

  def show
    @questions = @issue.issue_questions.includes(answers: :member)
    @recipient_count = @issue.club.members.active.count
  end

  # Mirrors IssuesController#deliver: an unsent issue is delivered now,
  # a sent issue gets its delivery emails again.
  def deliver
    recipients = @issue.club.members.active.count
    if @issue.sent?
      @issue.send_delivery_emails
      audit!("issue.resend", @issue, club: @issue.club.title, recipients: recipients)
      redirect_to admin_issue_path(@issue), notice: "Delivery emails resent to #{recipients} members."
    else
      @issue.deliver
      audit!("issue.deliver", @issue, club: @issue.club.title, recipients: recipients)
      redirect_to admin_issue_path(@issue), notice: "Issue delivered to #{recipients} members."
    end
  end

  private

  def set_issue
    @issue = Issue.find(params[:id])
  end
end
