class Admin::UsersController < AdminController
  include Admin::Paginatable

  SORTS = { "created_at" => :created_at, "email" => :email, "name" => :name }.freeze

  before_action :set_user, except: :index

  def index
    scope = User.all
    if params[:q].present?
      term = "%#{User.sanitize_sql_like(params[:q].strip.downcase)}%"
      scope = scope.where("LOWER(name) LIKE :t OR LOWER(email) LIKE :t OR LOWER(username) LIKE :t", t: term)
    end
    @users = paginate(apply_sort(scope, SORTS, default: "created_at"))
  end

  def show
    @memberships = @user.members.includes(:club).order(:created_at)
    @sessions = @user.sessions.order(created_at: :desc)
    @events = @user.events.order(created_at: :desc).limit(20)
    @sent_emails = SentEmail.where(user_id: @user.id).order(created_at: :desc).limit(50)
    @audit_rows = AdminAction.where(target: @user).recent
    @sole_owned_clubs = sole_owned_clubs
  end

  def edit
  end

  def update
    @user.assign_attributes(user_params)
    if @user.save
      changes = @user.saved_changes.except("updated_at")
      audit!("user.update", @user, { changes: changes }) if changes.any?
      redirect_to admin_user_path(@user), notice: "Saved"
    else
      render :edit, status: :unprocessable_entity
    end
  end

  def destroy
    if @user == current_admin
      return redirect_to admin_user_path(@user), alert: "You cannot delete yourself."
    end

    clubs = sole_owned_clubs
    if clubs.any?
      return redirect_to admin_user_path(@user),
        alert: "#{@user.email} is the only owner of #{clubs.map(&:title).to_sentence}. Give each club another owner or delete it first."
    end

    User.transaction do
      audit!("user.delete", @user, { email: @user.email })
      @user.destroy!
    end
    redirect_to admin_users_path, notice: "Deleted #{@user.email}"
  end

  def send_password_reset
    UserMailer.with(user: @user).password_reset.deliver_later
    audit!("user.password_reset", @user)
    redirect_to admin_user_path(@user), notice: "Password reset email sent to #{@user.email}"
  end

  private

  def set_user
    @user = User.find(params[:id])
  end

  def user_params
    permitted = params.require(:user).permit(:name, :email, :username, :timezone, :verified, :marketing_opted_out)
    if permitted.key?(:marketing_opted_out)
      opted_out = ActiveModel::Type::Boolean.new.cast(permitted.delete(:marketing_opted_out))
      permitted[:marketing_opted_out_at] = opted_out ? (@user.marketing_opted_out_at || Time.current) : nil
    end
    permitted
  end

  # Clubs where this user is the only owner. Deleting them would leave the club ownerless.
  def sole_owned_clubs
    @user.clubs.where(members: { role: :owner }).select { |club| club.members.where(role: :owner).count == 1 }
  end
end
