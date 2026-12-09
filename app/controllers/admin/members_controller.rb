class Admin::MembersController < AdminController
  before_action :set_member

  def update
    from = @member.role
    if @member.update(role: params.require(:member).require(:role))
      audit!("member.update", @member, club: @member.club.title, role: [ from, @member.role ])
      redirect_to admin_club_path(@member.club), notice: "Role updated."
    else
      redirect_to admin_club_path(@member.club), alert: @member.errors.full_messages.to_sentence
    end
  end

  def destroy
    club = @member.club
    if @member.owner? && @member.last_owner?
      return redirect_to admin_club_path(club), alert: "Can't remove the only owner. Make another member owner first."
    end

    @member.destroy!
    audit!("member.delete", @member, club: club.title, user: @member.user_email)
    redirect_to admin_club_path(club), notice: "Member removed."
  end

  private

  def set_member
    @member = Member.find(params[:id])
  end
end
