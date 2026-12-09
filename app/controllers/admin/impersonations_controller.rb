# Starts impersonation. The admin's own session stays alive and its ID is kept
# in the Rails session so ImpersonationExitsController can switch back.
class Admin::ImpersonationsController < AdminController
  def create
    user = User.find(params[:user_id])
    if user == current_admin
      return redirect_to admin_user_path(user), alert: "You cannot impersonate yourself."
    end

    admin_session_id = Current.session.id
    target_session = user.sessions.create!
    session[:admin_session_id] = admin_session_id
    session[:impersonation_session_id] = target_session.id
    cookies.signed.permanent[:session_token] = { value: target_session.id, httponly: true }
    audit!("user.impersonate.start", user)

    redirect_to main_app.root_path, notice: "You are now signed in as #{user.email}"
  end
end
