class ClubsController < ApplicationController
  include ClubAllowance

  layout "club"
  skip_before_action :authenticate, only: %i[random_question join_by_code]
  # verify_authorized except: :random_question

  before_action :set_session, only: :join_by_code
  before_action :set_club, only: %i[ show edit update destroy keep_going ]
  # One declaration: a second one for the same method would replace this. Signed out, an
  # invite link shows the club and asks for an email address, so it skips the check.
  before_action :require_verified_email, only: %i[ new create join_by_code join ],
                                         unless: -> { action_name == "join_by_code" && current_user.nil? }
  before_action :set_club_by_invite_code, only: %i[ join_by_code join ]

  throttle only: :create, to: 5, within: 1.hour, per: :user
  throttle only: :create, to: 10, within: 1.hour, per: :ip
  throttle only: :join, to: 20, within: 1.hour, per: :user
  guard_form only: :create
  before_action :check_club_allowance, only: %i[ new create ]

  # GET /clubs. Home: Up next, then the clubs list. Skip for now reloads
  # it with skip[] (into the up_next frame with Turbo).
  def index
    @up_next = UpNext.new(current_user, skipped: params[:skip], first: params[:question])
    @clubs_list = ClubsList.new(current_user, @up_next)
  end

  # GET /clubs/1
  def show
    redirect_to club_issues_path(@club)
  end

  # GET /clubs/new. ?questions= names the pack the club starts with, ?like= a club whose
  # schedule it copies.
  def new
    @club = Club.new(question_pack: QuestionPack[params[:questions]], **schedule_like(params[:like]))
  end

  def random_question
    @club = Club.find(params[:id])
    random_question = Question.order("RANDOM()").first

    if random_question
      render json: { prompt: random_question.prompt, asked_by: random_question.asked_by }
    else
      render json: { error: "No questions available" }, status: :not_found
    end
  rescue ActiveRecord::RecordNotFound
    render json: { error: "Club not found" }, status: :not_found
  rescue StandardError => e
    render json: { error: e.message }, status: :internal_server_error
  end

  # GET /clubs/1/edit
  def edit
  end

  # POST /clubs
  def create
    @club = Club.new(club_params)
    @club.question_pack = QuestionPack[params[:questions]]
    @club.members.build(user: current_user, role: :owner, activated_at: Time.current)

    if @club.save
      redirect_to club_url(@club), notice: "Club created."
    else
      flash.now[:alert] = @club.errors.full_messages.join("<br/>")
      render :new, status: :unprocessable_entity
    end
  end

  # PATCH/PUT /clubs/1
  def update
    @club.assign_attributes(club_params)
    saved = keep_admin_suspension && @club.save
    respond_to do |format|
      if saved
        format.html { redirect_to edit_club_url(@club), notice: "Club updated." }
        format.turbo_stream {
          flash.now[:notice] = "Club updated."
          render turbo_stream: [
            turbo_stream.replace("club_form", partial: "form", locals: { club: @club })
          ]
        }
      else
        flash.now[:alert] = @club.errors.full_messages.join("<br/>")
        format.html { render :edit, status: :unprocessable_entity }
        format.turbo_stream {
          render turbo_stream: [
            turbo_stream.update("flash", partial: "shared/toast"),
            turbo_stream.replace("club_form", partial: "form", locals: { club: @club })
          ], status: :unprocessable_entity
        }
      end
    end
  end

  # POST /clubs/1/keep_going. The owner turns a group letter that went out into a club.
  def keep_going
    if @club.keep_going!
      redirect_to edit_club_path(@club), notice: "It's a club now, and the next issue is open. Give it a new name and pick how often it goes out."
    else
      redirect_to club_path(@club), alert: "You can do this once the letter is out."
    end
  end

  # DELETE /clubs/1
  def destroy
    @club.destroy!
    redirect_to clubs_url, notice: "Club deleted."
  end

  # GET /join/:invite_code shows a confirmation page. Joining changes state, so it is a POST.
  # Signed out, it asks for a name and an email address instead (JoinRequestsController),
  # and someone who signs in from there comes back here.
  def join_by_code
    session[:redirect_path] = request.fullpath unless current_user
    render current_user ? :join : "join_requests/new", layout: "application"
  end

  # POST /join/:invite_code. Joining by link is an explicit action, so the member is active at once.
  def join
    membership = @club.membership(current_user)
    if membership&.active?
      redirect_to club_url(@club), notice: "You're already in this club."
    elsif membership
      membership.accept_invitation
      redirect_to club_url(@club), notice: "You joined the club."
    elsif @club.full?
      redirect_to clubs_url, alert: "#{@club.title} is full. Ask whoever runs it to make room."
    else
      member = @club.members.build(user: current_user, role: :member, activated_at: Time.current)
      if member.save
        redirect_to club_url(@club), notice: "You joined the club."
      else
        redirect_to clubs_url, alert: member.errors.full_messages.join("<br/>")
      end
    end
  end

  private

  # "Start your own" from home's tip: the schedule and sections of a club they're in.
  def schedule_like(club_id)
    club = current_user.members.active.find_by(club_id: club_id)&.club if club_id.present?
    return {} unless club

    club.slice(:delivery_frequency, :delivery_day, :delivery_time, :default_number_questions, :sections).symbolize_keys
  end

  # Only an admin can lift an admin suspension.
  def keep_admin_suspension
    return true unless @club.active? && @club.paused_reason_was == "admin"

    @club.active = false
    @club.errors.add(:base, "MailPals paused this club. Get in touch with us to restart it.")
    false
  end
    # Use callbacks to share common setup or constraints between actions.
    def set_club
      @club = Club.find(params[:id])
      authorize! @club
    end

    def set_club_by_invite_code
      @club = Club.find_by!(invite_code: params[:invite_code])
    end

    # Only allow a list of trusted parameters through.
    def club_params
      return params.require(:club).permit(:title, :active, :honoree_name, :honoree_email, sections: []) if @club&.one_off?

      params.require(:club).permit(:title, :description, :active, :default_number_questions, :delivery_time, :delivery_frequency, :delivery_day, :timezone, :show_stats, sections: [])
    end
end
