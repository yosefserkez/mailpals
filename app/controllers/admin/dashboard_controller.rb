class Admin::DashboardController < AdminController
  def show
    @metrics = Admin::Metrics.new(window: params[:window])
  end
end
