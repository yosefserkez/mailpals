namespace :preferences do
  desc "Which photo layout members prefer: Row or Stack, and how often they switch"
  task report: :environment do
    users = User.where("json_extract(preferences, '$.photo_layout') IS NOT NULL")
    counts = users.group(Arel.sql("json_extract(preferences, '$.photo_layout')")).count
    switched = users.where("json_extract(preferences, '$.photo_layout_switches') > 1").count
    puts "Photo layout (members who chose; everyone else sees the default, #{User::PHOTO_LAYOUTS.first}):"
    User::PHOTO_LAYOUTS.each { |layout| puts "  #{layout}: #{counts.fetch(layout, 0)}" }
    puts "  switched back and forth: #{switched}"
    puts "  never chose: #{User.count - users.count}"
  end
end
