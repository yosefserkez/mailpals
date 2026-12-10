class PagesController < ApplicationController
  skip_before_action :authenticate
  before_action :set_session, only: :landing
  def landing
  end

  # The landing page frame polls this. Public, and the counts are cached in LandingStats.
  def stats
    render partial: "pages/landing_stats", locals: { stats: LandingStats.current }
  end
end
