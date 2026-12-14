class AddPhotoCaptionsToAnswersAndDrafts < ActiveRecord::Migration[8.1]
  # A caption for each photo, keyed by the photo's blob id, so it follows the photo from
  # the draft to the answer. The draft holds only captions that differ from the answer's.
  def change
    add_column :answers, :photo_captions, :json, null: false, default: {}
    add_column :answer_drafts, :photo_captions, :json, null: false, default: {}
  end
end
