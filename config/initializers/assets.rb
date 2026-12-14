# Be sure to restart your server when you modify this file.

# Version of your assets, change this if you want to expire all your assets.
Rails.application.config.assets.version = "1.0"

# Add additional assets to the asset load path.
# Rails.application.config.assets.paths << Emoji.images_path

# The email stylesheet (lib/tasks/mailer_css.rake), served as "mailer.css" for premailer.
# It sits outside app/assets so `stylesheet_link_tag :app` never puts it on a web page.
Rails.application.config.assets.paths << Rails.root.join("lib/assets/builds")
