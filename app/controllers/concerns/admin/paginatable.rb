# Offset pagination and allowlisted sorting for admin tables.
module Admin::Paginatable
  extend ActiveSupport::Concern

  PER_PAGE = 25

  included do
    helper_method :current_page, :total_pages, :sort_column, :sort_direction
  end

  private

  def paginate(scope, per_page: PER_PAGE)
    @total_count = scope.count
    @per_page = per_page
    scope.limit(per_page).offset((current_page - 1) * per_page)
  end

  def current_page
    [ params[:page].to_i, 1 ].max
  end

  def total_pages
    [ (@total_count.to_f / @per_page).ceil, 1 ].max
  end

  # sortable: { "param value" => column or Arel node }. Never interpolates params.
  def apply_sort(scope, sortable, default:)
    key = sortable.key?(params[:sort]) ? params[:sort] : default
    @sort_column = key
    scope.order(sortable.fetch(key) => sort_direction)
  end

  def sort_column
    @sort_column
  end

  def sort_direction
    params[:direction] == "asc" ? :asc : :desc
  end
end
