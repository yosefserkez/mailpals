# Base class for every platform admin screen, and for Mission Control (/jobs).
#
# Redirects use main_app helpers: inside Mission Control's isolated engine a
# bare root_path resolves to /jobs/.
class AdminController < ApplicationController
  skip_before_action :authenticate
  before_action :require_admin

  layout "admin"

  helper_method :current_admin

  private

  def current_admin
    Current.user
  end

  def require_admin
    unless set_session
      session[:redirect_path] = request.fullpath
      return redirect_to main_app.sign_in_path
    end

    unless Current.user.admin_email?
      return redirect_to main_app.root_path, alert: "You are not authorized to access this page."
    end

    redirect_to main_app.admin_confirmation_path unless Current.user.admin? || skip_admin_confirmation?
  end

  # Overridden by the confirmation page, which listed but unconfirmed admins must reach.
  def skip_admin_confirmation?
    false
  end

  def audit!(action, target = nil, details = {})
    AdminAction.record!(admin: current_admin, action: action, target: target, details: details, request: request)
  end
end
