namespace :photos do
  # Before the storage fix, a failed upload left an answer photo saved with no file behind
  # it: a broken image in the newsletter, and an "answer" that counts as answered.
  desc "List answer photos whose file isn't in storage. REMOVE=1 deletes those records."
  task missing: :environment do
    remove = ENV["REMOVE"] == "1"
    missing = 0
    ActiveStorage::Attachment.where(record_type: %w[Answer AnswerDraft], name: "images").includes(:blob).find_each do |attachment|
      blob = attachment.blob
      next if blob.service.exist?(blob.key)

      missing += 1
      puts "#{attachment.record_type} ##{attachment.record_id}: #{blob.filename} (uploaded #{blob.created_at.to_date}, attachment ##{attachment.id})"
      next unless remove

      attachment.delete # SQL deletes: there is no file to purge
      ActiveStorage::Blob.where(id: blob.id).delete_all # Blob#delete deletes the file, not the row
    end
    puts remove ? "Removed #{missing} missing photos." : "#{missing} missing photos. Run with REMOVE=1 to delete them."
  end
end
