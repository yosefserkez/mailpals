class Admin::UserSessionsController < AdminController
  def destroy
    user = User.find(params[:user_id])
    # destroy_all, not delete_all, so each session logs a signed_out event.
    count = user.sessions.destroy_all.size
    audit!("user.sessions.revoke", user, { count: count })
    redirect_to admin_user_path(user), notice: "Revoked #{count} #{"session".pluralize(count)}"
  end
end
