class Admin::DashboardController < AdminController
  def show
    @metrics = Admin::Metrics.new(window: params[:window])
    @growth = Admin::Growth.new
    @engagement = Admin::Engagement.new(window: params[:window])
    @email = Admin::EmailStats.new(window: params[:window])
  end
end
