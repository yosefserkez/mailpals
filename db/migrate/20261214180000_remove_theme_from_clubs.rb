# Clubs no longer pick a theme. Pages follow the device's light or dark mode
# (docs/plans/2026-12-14-1800-feat-design-system-plan.md).
class RemoveThemeFromClubs < ActiveRecord::Migration[8.1]
  def change
    remove_column :clubs, :theme, :string, default: "base"
  end
end
