# One unsaved draft per member per question. It holds typed words that differ from the
# saved answer, photos picked but not saved, and saved photos marked for removal.
class CreateAnswerDrafts < ActiveRecord::Migration[8.1]
  def change
    create_table :answer_drafts do |t|
      t.references :member, null: false, foreign_key: true
      t.references :issue_question, null: false, foreign_key: true
      t.text :content
      t.json :removed_image_ids, null: false, default: []
      t.timestamps
    end
    add_index :answer_drafts, %i[member_id issue_question_id], unique: true
  end
end
