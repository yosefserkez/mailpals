class Admin::DashboardController < AdminController
  def show
    @metrics = Admin::Metrics.new(window: params[:window])
    @engagement = Admin::Engagement.new(window: params[:window])
  end
end
