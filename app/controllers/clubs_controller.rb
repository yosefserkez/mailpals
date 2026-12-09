class ClubsController < ApplicationController
  layout "club"
  skip_before_action :authenticate, only: %i[random_question]
  # verify_authorized except: :random_question

  before_action :set_club, only: %i[ show edit update destroy ]
  before_action :require_verified_email, only: %i[ new create join_by_code join ]
  before_action :set_club_by_invite_code, only: %i[ join_by_code join ]

  throttle only: :create, to: 5, within: 1.hour, per: :user
  throttle only: :create, to: 10, within: 1.hour, per: :ip

  # GET /clubs or /clubs.json
  def index
    clubs = authorized_scope(Club.all)

    if params[:sort_by].present? && (sort_option = helpers.sort_options[params[:sort_by]])
      clubs = clubs.public_send(sort_option[:scope], sort_option[:direction])
    else
      clubs = clubs.order(created_at: :desc) # default sort
    end
    @active_clubs = clubs.active
    @inactive_clubs = clubs.inactive
  end

  # GET /clubs/1 or /clubs/1.json
  def show
    redirect_to club_issues_path(@club)
  end

  # GET /clubs/new
  def new
    @club = Club.new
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

  # POST /clubs or /clubs.json
  def create
    @club = Club.new(club_params)
    @club.members.build(user: current_user, role: :owner, activated_at: Time.current)

    respond_to do |format|
      if @club.save
        format.html { redirect_to club_url(@club), notice: "Club was successfully created." }
        format.json { render :show, status: :created, location: @club }
      else
        flash.now[:alert] = @club.errors.full_messages.join("<br/>")
        format.html { render :new, status: :unprocessable_entity }
        format.json { render json: @club.errors, status: :unprocessable_entity }
      end
    end
  end

  # PATCH/PUT /clubs/1 or /clubs/1.json
  def update
    @club.assign_attributes(club_params)
    saved = keep_admin_suspension && @club.save
    respond_to do |format|
      if saved
        format.html { redirect_to edit_club_url(@club), notice: "Club was successfully updated." }
        format.json { render :show, status: :ok, location: @club }
        format.turbo_stream {
          flash.now[:notice] = "Club was successfully updated."
          render turbo_stream: [
            turbo_stream.replace("club_form", partial: "form", locals: { club: @club })
          ]
        }
      else
        flash.now[:alert] = @club.errors.full_messages.join("<br/>")
        format.html { render :edit, status: :unprocessable_entity }
        format.json { render json: @club.errors, status: :unprocessable_entity }
        format.turbo_stream {
          render turbo_stream: [
            turbo_stream.replace("club_form", partial: "form", locals: { club: @club })
          ], status: :unprocessable_entity
        }
      end
    end
  end

  # DELETE /clubs/1 or /clubs/1.json
  def destroy
    @club.destroy!

    respond_to do |format|
      format.html { redirect_to clubs_url, notice: "Club was successfully destroyed." }
      format.json { head :no_content }
    end
  end

  # GET /join/:invite_code shows a confirmation page. Joining changes state, so it is a POST.
  def join_by_code
    render :join, layout: "application"
  end

  # POST /join/:invite_code. Joining by link is an explicit action, so the member is active at once.
  def join
    membership = @club.membership(current_user)
    if membership&.active?
      redirect_to club_url(@club), notice: "You are already a member of this club"
    elsif membership
      membership.accept_invitation
      redirect_to club_url(@club), notice: "You have joined the club"
    else
      member = @club.members.build(user: current_user, role: :member, activated_at: Time.current)
      if member.save
        redirect_to club_url(@club), notice: "You have joined the club"
      else
        redirect_to clubs_url, alert: member.errors.full_messages.join("<br/>")
      end
    end
  end

  private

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
      params.require(:club).permit(:title, :description, :active, :default_number_questions, :delivery_time, :delivery_frequency, :delivery_day, :timezone, :theme, sections: [])
    end
end
