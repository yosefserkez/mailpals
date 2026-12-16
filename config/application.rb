require_relative "boot"

require "rails/all"

# Require the gems listed in Gemfile, including any gems
# you've limited to :test, :development, or :production.
Bundler.require(*Rails.groups)

module Mailpals
  class Application < Rails::Application
    # Initialize configuration defaults for originally generated Rails version.
    config.load_defaults 8.1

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
    # AdminController handles auth; Mission Control 1.x otherwise adds closed HTTP basic auth.
    config.mission_control.jobs.http_basic_auth_enabled = false
    # Nothing is for search engines unless its controller says so (SearchIndexable). A default
    # header, so it also covers photos (Active Storage), engines and any new page.
    config.action_dispatch.default_headers = config.action_dispatch.default_headers.merge("X-Robots-Tag" => "noindex")
    # Solid Errors' pages (/admin/errors) sit behind the same admin login.
    config.solid_errors.base_controller_class = "AdminController"
  end
end
