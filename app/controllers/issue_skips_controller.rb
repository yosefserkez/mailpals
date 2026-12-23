# "Sit this one out" (IssueSkip): from an email link, where the AnswerLink token is the
# only credential, or signed in, under the issue. GET only asks: mail scanners open links.
class IssueSkipsController < ApplicationController
  include AnswerLinkAccess
  skip_before_action :authenticate, if: -> { params[:token].present? }
  before_action :set_member_and_issue
  layout "issue"

  def show
  end

  def create
    IssueSkip.sit_out!(@member, @issue)
    redirect_to @skip_path, status: :see_other
  end

  def destroy
    IssueSkip.undo!(@member, @issue)
    redirect_to @answer_path, notice: "You're back in. One line is plenty.", status: :see_other
  end

  private

  def set_member_and_issue
    if params[:token].present?
      @skip_path = skip_link_path(token: params[:token])
      @answer_path = answer_link_path(token: params[:token])
      return resolve_link
    end

    @club = Club.find(params[:club_id])
    authorize! @club, to: :show?
    @issue = @club.issues.find(params[:issue_id])
    return redirect_to club_issue_path(@club, @issue), alert: "This issue already went out." if @issue.sent?

    authorize! @issue, to: :sit_out?
    @member = @club.active_membership(current_user)
    @skip_path = club_issue_skip_path(@club, @issue)
    @answer_path = club_issue_new_reply_path(@club, @issue)
  end
end
