require_relative "boot"

require "rails/all"

# Require the gems listed in Gemfile, including any gems
# you've limited to :test, :development, or :production.
Bundler.require(*Rails.groups)

module Mailpals
  class Application < Rails::Application
    # Initialize configuration defaults for originally generated Rails version.
    config.load_defaults 8.0

    # Please, add to the `ignore` list any other `lib` subdirectories that do
    # not contain `.rb` files, or that should not be reloaded or eager loaded.
    # Common ones are `templates`, `generators`, or `middleware`, for example.
    config.autoload_lib(ignore: %w[assets tasks])

    # Configuration for the application, engines, and railties goes here.
    #
    # These settings can be overridden in specific environments using the files
    # in config/environments, which are processed later.
    #
    # config.time_zone = "Central Time (US & Canada)"
    # config.eager_load_paths << Rails.root.join("extras")
    config.active_storage.variant_processor = :vips
    config.mission_control.jobs.base_controller_class = "AdminController"
    # 1.x turns on its own HTTP basic auth by default, which would lock admins
    # out on upgrade. 0.5.x has no such option and raises on unknown keys.
    if Gem.loaded_specs["mission_control-jobs"].version >= Gem::Version.new("1.0")
      config.mission_control.jobs.http_basic_auth_enabled = false
    end
  end
end
