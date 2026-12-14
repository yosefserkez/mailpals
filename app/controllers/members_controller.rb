class MembersController < ApplicationController
  layout "club"
  skip_before_action :authenticate, only: %i[unsubscribe process_unsubscribe]
  before_action :set_club, except: %i[accept deny unsubscribe process_unsubscribe]
  before_action :require_verified_email, only: %i[new create resend_invitation accept]
  include MembersHelper

  HELD_NOTICE = "Saved. This invitation goes out once we've had a quick look."

  throttle only: :create, to: 20, within: 10.minutes, per: :user
  throttle only: :create, to: 60, within: 1.hour, per: :ip
  throttle only: :resend_invitation, to: 10, within: 10.minutes, per: :user
  guard_form only: :create

  # GET /members or /members.json
  def index
    authorize! @club, to: :show?
    @members = visible_members
  end

  # GET /members/1 or /members/1.json
  def show
    authorize! @club, to: :show?
    @members = @club.members
    render :index
  end

  # GET /members/new
  def new
    @member = @club.members.build
    authorize! @club, to: :manage?
  end

  # GET /members/1/edit
  def edit
    @member = @club.members.find(params[:id])
    authorize! @member, to: :update?
  end

  # POST /members or /members.json
  def create
    authorize! @club, to: :manage?
    # Invitees start pending and must accept (opt-in). MemberInvitation enforces InviteLimits.
    @member = MemberInvitation.create(club: @club, inviter: current_user, email: member_params[:user_email],
                                      display_name: member_params[:display_name], role: grantable_role(member_params[:role]))

    respond_to do |format|
      if @member.persisted?
        # A held invitation (InviteLimits.hold?) is saved but waits for us before it's sent.
        notice = @member.invitation_held_at ? HELD_NOTICE : "Invitation sent."
        format.turbo_stream do
          flash.now[:notice] = notice if @member.invitation_held_at
          render turbo_stream: [
            turbo_stream.append("members-table-body", partial: "members/member", locals: { member: @member }),
            (turbo_stream.update("flash", partial: "shared/toast") if @member.invitation_held_at)
          ].compact
        end
        format.html { redirect_to club_members_url(@club), notice: notice }
      else
        flash.now[:alert] = @member.errors.full_messages.join("\n")
        format.turbo_stream do
          render turbo_stream: [
            turbo_stream.update("new_member_form", partial: "form", locals: { member: @member }),
            turbo_stream.update("flash", partial: "shared/toast")
          ], status: :unprocessable_entity
        end
        format.html { render :new, status: :unprocessable_entity }
      end
    end
  end

  # PATCH/PUT /members/1 or /members/1.json
  def update
    @member = @club.members.find(params[:id])
    authorize! @member, to: :update?

    # A refused role change saves nothing and says only why: never "updated" beside it.
    if (refusal = role_change_refusal(member_params[:role]))
      flash.now[:alert] = refusal
      respond_to do |format|
        format.turbo_stream do
          render turbo_stream: [
            turbo_stream.update("flash", partial: "shared/toast"),
            turbo_stream.replace(@member, partial: "members/member", locals: { member: @member })
          ]
        end
        format.html { redirect_to club_members_path(@club), alert: refusal }
      end
      return
    end

    if @member.update(member_params)
      respond_to do |format|
        flash.now[:notice] = "#{@member.display_name} updated."
        format.turbo_stream do
          render turbo_stream: [
            turbo_stream.update("flash", partial: "shared/toast"),
            turbo_stream.replace(@member, partial: "members/member", locals: { member: @member })
          ]
        end
      end
    else
      flash.now[:alert] = @member.errors.full_messages.join(", ")
      respond_to do |format|
        format.turbo_stream do
          render turbo_stream: turbo_stream.replace("edit_member_#{@member.id}", partial: "form", locals: { member: @member })
        end
      end
    end
  end

  def accept
    @member = Member.find_by!(club_id: params[:club_id], user: current_user)
    @member.accept_invitation unless @member.active?
    redirect_to clubs_path, notice: "Invitation accepted."
  end

  def deny
    @member = Member.find_by(club_id: params[:club_id], user: current_user)
    @member.destroy
    redirect_to clubs_path, notice: "Invitation declined."
  end

  def unsubscribe
    @member = Member.find_by_token_for!(:club_unsubscribe, params[:token])
    @club = @member.club
    unless @member
      redirect_to root_path, alert: "That unsubscribe link doesn't work anymore. Use the link in a newer club email."
    end
    render layout: "application"
  end

  def process_unsubscribe
    @member = Member.find_by_token_for!(:club_unsubscribe, params[:token])
    @member.destroy
    redirect_to root_path, notice: "You left the club. No more emails from it will land in your inbox."
  end

  def destroy
    @member = @club.members.find(params[:id])
    authorize! @member
    @member.destroy!

    respond_to do |format|
      format.turbo_stream { render turbo_stream: turbo_stream.remove(@member) }
      format.html { redirect_to club_members_path(@club), notice: "Member removed." }
    end
  end

  def change_role
    unless current_user.owner_of?(@club)
      redirect_to club_members_path(@club), alert: "Only the club owner can change roles."
      return
    end
    @member = @club.members.find(params[:id])
    @member.update(role: params[:role])
    respond_to do |format|
      format.turbo_stream { render turbo_stream: turbo_stream.replace(@member, partial: "members/member", locals: { member: @member }) }
      format.html { redirect_to club_members_path(@club), notice: "Role changed." }
    end
  end

  def resend_invitation
    authorize! @club, to: :manage?
    @member = @club.members.find(params[:id])

    if @member.active?
      redirect_to club_members_path(@club), alert: "#{@member.display_name} has already joined."
    elsif @member.invitation_held_at
      redirect_to club_members_path(@club), notice: HELD_NOTICE
    elsif @member.invitation_sent_at&.after?(InviteLimits::RESEND_COOLDOWN.ago)
      redirect_to club_members_path(@club), alert: "An invitation went out less than an hour ago. Try again later."
    else
      MemberInvitation.send_email(@member, inviter: current_user)
      redirect_to club_members_path(@club), notice: "Invitation resent."
    end
  end

  private

  # Only allow a list of trusted parameters through.
  def member_params
    params.require(:member).permit(:display_name, :user_email, :role, hidden_member_ids: [])
  end

  # Why a role change can't happen, or nil when it can (or there's none). You can't give
  # anyone a role above your own (only an owner makes an owner), change the role of
  # someone above you, or, as a plain member, change roles at all: members may edit their
  # own row, so this is what stops them promoting themselves.
  def role_change_refusal(role)
    return if role.blank? || role == @member.role

    actor = @club.membership(current_user)
    rank = ->(name) { Member.roles.fetch(name.to_s) }
    if !Member.roles.key?(role) || !actor&.can_manage?
      "You can't change #{@member.display_name}'s role."
    elsif rank.(role) > rank.(actor.role)
      "Only an owner can make someone an #{role}."
    elsif rank.(@member.role) > rank.(actor.role)
      "Only an owner can change an owner's role."
    end
  end

  # The inviter can't grant a role above their own, so only an owner can add an owner.
  def grantable_role(role)
    inviter = @club.membership(current_user)
    return "member" unless Member.roles.key?(role) && inviter
    Member.roles[role] <= Member.roles[inviter.role] ? role : "member"
  end

  def set_club
    @club = Club.find(params[:club_id])
  end
end
