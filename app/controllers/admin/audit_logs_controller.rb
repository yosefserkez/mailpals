class Admin::AuditLogsController < AdminController
  include Admin::Paginatable

  def index
    scope = AdminAction.recent
    scope = scope.where(action: params[:action_name]) if params[:action_name].present?
    scope = scope.where(target_type: params[:target_type]) if params[:target_type].present?
    scope = scope.where(admin_user_id: params[:admin_user_id]) if params[:admin_user_id].present?

    @actions = AdminAction.distinct.order(:action).pluck(:action)
    @target_types = AdminAction.where.not(target_type: nil).distinct.order(:target_type).pluck(:target_type)
    @admin_actions = paginate(scope)
  end
end
