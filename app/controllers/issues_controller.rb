class IssuesController < ApplicationController
  layout :resolve_layout
  before_action :set_issue, only: %i[ show edit update destroy deliver ]

  before_action :authorize_club_manager, only: %i[ new create ]

  throttle only: :deliver, to: 5, within: 1.hour, per: :user

  # GET /issues or /issues.json
  def index
    @club = Club.find(params[:club_id])
    authorize! @club, to: :show?
    @in_progress = @club.issues.in_progress
    # The open issue also delivers in the future; it shows once, above "Next up".
    @upcoming = @club.issues.upcoming.unsent.where.not(id: @in_progress.select(:id)).chronological
    @scrapbook = Scrapbook.new(@club, @club.membership(current_user))
    @oldest_first = params[:order] == "oldest"
    direction = @oldest_first ? :asc : :desc
    @sent = @club.issues.where.not(sent_at: nil).reorder(sent_at: direction, id: direction)
  end

  # GET /issues/1 or /issues/1.json
  def show
  end

  # GET /issues/new. Issues come from the club's schedule, so there's no form: back to
  # the club, where the Admin menu edits the next issue.
  def new
    redirect_to club_issues_path(params[:club_id])
  end

  # GET /issues/1/edit
  def edit
    redirect_to club_issue_path(@issue.club, @issue), notice: "This issue already went out, so you can't edit it." if @issue.sent?
    @club = Club.find(params[:club_id])
    @issue = @club.issues.find(params[:id])
  end

  # POST /issues or /issues.json
  def create
    @issue = Issue.new(issue_params)

    respond_to do |format|
      if @issue.save
        format.html { redirect_to issue_url(@issue), notice: "Issue created." }
        format.json { render :show, status: :created, location: @issue }
      else
        format.html { render :new, status: :unprocessable_entity }
        format.json { render json: @issue.errors, status: :unprocessable_entity }
      end
    end
  end

  def update
    respond_to do |format|
      if @issue.update(issue_params)
        format.turbo_stream do
          flash.now[:notice] = "Issue updated."
          render turbo_stream: turbo_stream.replace(
            "issue_form",
            partial: "form",
            locals: { issue: @issue }
          )
        end
        format.html { redirect_to edit_club_issue_path(@issue.club, @issue), notice: "Issue updated." }
      else
        format.turbo_stream do
          render turbo_stream: turbo_stream.replace(
            "issue_form",
            partial: "form",
            locals: { issue: @issue }
          )
        end
        format.html { render :edit, status: :unprocessable_entity }
      end
    end
  end

  # DELETE /issues/1 or /issues/1.json
  def destroy
    @issue.destroy!

    respond_to do |format|
      format.html { redirect_to issues_url, notice: "Issue deleted." }
      format.json { head :no_content }
    end
  end

  def deliver
    if @issue.sent?
      redirect_to club_issue_path(@issue.club, @issue), alert: "This issue was already sent. It can't be sent again."
    elsif @club.inactive?
      redirect_to club_issue_path(@issue.club, @issue), alert: "This club is paused. Activate it to send issues."
    else
      outcome = @issue.deliver
      redirect_to club_issue_path(@issue.club, @issue), notice: Issue.delivery_notice(outcome)
    end
  end

  private
    def authorize_club_manager
      authorize! Club.find(params[:club_id]), to: :manage?
    end

  def resolve_layout
    case action_name
    when "edit", "show", "new"
      "issue"
    else
      "club"
    end
  end

  # Use callbacks to share common setup or constraints between actions.
  def set_issue
    @issue = Issue.find(params[:id] || params[:issue_id])
    authorize! @issue
    @club = @issue.club
  end

  def issue_params
    params.require(:issue).permit(:title, :deliver_at, :open_at, sections: [], issue_questions_attributes: [ :id, :prompt, :asked_by, :category, :priority, :_destroy ])
  end
end
