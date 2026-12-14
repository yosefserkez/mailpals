class Admin::ClubsController < AdminController
  include Admin::Paginatable

  before_action :set_club, only: %i[show edit update destroy]

  def index
    scope = Club.all
    scope = scope.where("clubs.title LIKE ?", "%#{Club.sanitize_sql_like(params[:q])}%") if params[:q].present?
    scope = filter_by_status(scope, params[:status])

    @clubs = paginate(apply_sort(scope, { "created" => :created_at, "title" => :title }, default: "created")).to_a
    ids = @clubs.map(&:id)
    @member_counts = Member.active.where(club_id: ids).group(:club_id).count
    @next_deliveries = Issue.unsent.where(club_id: ids).group(:club_id).minimum(:deliver_at)
  end

  def show
    @members = @club.members.includes(:user).order(role: :desc, created_at: :asc)
    @issues = @club.issues.order(deliver_at: :desc)
  end

  def edit
  end

  def update
    @club.assign_attributes(club_params)
    @club.suspend_by_admin if @club.inactive?
    if @club.save
      audit!("club.update", @club, @club.saved_changes.except("updated_at"))
      redirect_to admin_club_path(@club), notice: "Club updated."
    else
      render :edit, status: :unprocessable_entity
    end
  end

  def destroy
    @club.destroy!
    audit!("club.delete", @club, title: @club.title)
    redirect_to admin_clubs_path, notice: "Club deleted."
  end

  private

  def filter_by_status(scope, status)
    case status
    when "active" then scope.active
    when "winding_down" then scope.winding_down
    when "paused" then scope.inactive
    when *Club::PAUSE_REASONS.map { |reason| "paused_#{reason}" } then scope.paused_for(status.delete_prefix("paused_"))
    else scope
    end
  end

  def set_club
    @club = Club.find(params[:id])
  end

  def club_params
    params.require(:club).permit(:title, :description, :active, :timezone, :delivery_frequency, :delivery_day, :delivery_time, :member_limit)
  end
end
