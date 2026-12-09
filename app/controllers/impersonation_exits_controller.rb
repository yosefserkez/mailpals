# Ends impersonation. Lives outside the admin gate because the signed-in user
# is the impersonated one. It restores the admin session only when the current
# session is the one impersonation created and the stored session still belongs
# to an admin.
class ImpersonationExitsController < ApplicationController
  def destroy
    impersonation_id = session.delete(:impersonation_session_id)
    admin_session_id = session.delete(:admin_session_id)

    return redirect_to(root_path) if impersonation_id.nil? && admin_session_id.nil?

    target_session = Current.session
    admin_session = Session.find_by(id: admin_session_id)

    if impersonation_id == target_session.id && admin_session&.user&.admin?
      target_session.destroy
      cookies.signed.permanent[:session_token] = { value: admin_session.id, httponly: true }
      AdminAction.record!(admin: admin_session.user, action: "user.impersonate.stop", target: target_session.user, request: request)
      redirect_to admin_user_path(target_session.user), notice: "Back to your own account."
    else
      target_session.destroy
      cookies.delete(:session_token)
      redirect_to sign_in_path, notice: "Signed out."
    end
  end
end
