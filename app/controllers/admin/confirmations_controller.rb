class Admin::ConfirmationsController < AdminController
  def show
    redirect_to admin_root_path if current_admin.admin?
  end

  private

  def skip_admin_confirmation?
    true
  end
end
