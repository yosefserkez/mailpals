namespace :link_previews do
  # Answers saved before link previews existed have none. New and changed answers queue
  # their own (Answer#request_link_previews).
  desc "Queue link previews for answers saved in the last DAYS days (default 30)."
  task backfill: :environment do
    days = ENV.fetch("DAYS", "30").to_i
    urls = Answer.where(updated_at: days.days.ago..).where("content LIKE ?", "%http%")
                 .pluck(:content).flat_map { |content| LinkPreview.urls_in(content) }.uniq
    LinkPreview.request(urls)
    puts "Queued previews for #{urls.size} links from the last #{days} days."
  end
end
