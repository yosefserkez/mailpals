class MovePhotoAnswerWordsToCaptions < ActiveRecord::Migration[8.1]
  # A photo answer now shows the name and a caption under each photo, and no words of its
  # own. Words an older form saved with photos become the first photo's caption, when that
  # photo has none. The words stay on the answer, so nothing is lost and down has nothing
  # to undo.
  def up
    answer_ids = select_values(<<~SQL)
      SELECT DISTINCT record_id FROM active_storage_attachments WHERE record_type = 'Answer' AND name = 'images'
    SQL
    answer_ids.each_slice(500) do |ids|
      select_rows(<<~SQL).each do |id, content, captions|
        SELECT id, content, photo_captions FROM answers
        WHERE id IN (#{ids.map(&:to_i).join(",")}) AND TRIM(COALESCE(content, '')) <> ''
      SQL
        blob_id = select_value(<<~SQL).to_s
          SELECT blob_id FROM active_storage_attachments
          WHERE record_type = 'Answer' AND name = 'images' AND record_id = #{id.to_i} ORDER BY id LIMIT 1
        SQL
        captions = captions.is_a?(Hash) ? captions : JSON.parse(captions.presence || "{}")
        next if captions[blob_id].present?

        captions[blob_id] = content.squish
        execute "UPDATE answers SET photo_captions = #{quote(captions.to_json)} WHERE id = #{id.to_i}"
      end
    end
  end

  def down
  end
end
