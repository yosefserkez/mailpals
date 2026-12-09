class Admin::IssuesController < AdminController
  include Admin::Paginatable

  before_action :set_issue, only: %i[show deliver]

  def index
    @status = params[:status] == "sent" ? "sent" : "upcoming"
    scope = Issue.includes(:club)
    scope = if @status == "sent"
      scope.sent
    else
      scope.unsent.order(deliver_at: :asc)
    end
    @issues = paginate(scope)
  end

  def show
    @questions = @issue.issue_questions.includes(answers: :member)
    @recipient_count = @issue.club.active_members.count
  end

  def deliver
    recipients = @issue.club.active_members.count
    if @issue.sent? && params[:intent] != "resend"
      return redirect_to admin_issue_path(@issue), alert: "This issue was already delivered. Reload the page and confirm again to resend it."
    end

    if @issue.sent?
      @issue.send_delivery_emails
      audit!("issue.resend", @issue, club: @issue.club.title, recipients: recipients)
      redirect_to admin_issue_path(@issue), notice: "Delivery emails resent to #{recipients} members."
    else
      outcome = @issue.deliver
      audit!("issue.deliver", @issue, club: @issue.club.title, recipients: recipients, outcome: outcome)
      redirect_to admin_issue_path(@issue), notice: Issue.delivery_notice(outcome)
    end
  end

  private

  def set_issue
    @issue = Issue.find(params[:id])
  end
end
