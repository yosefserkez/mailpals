# The order a member puts their photos in (blob ids, long press and drag in the answer
# form). Empty means the order they were added. The draft keeps only a changed order.
class AddPhotoOrderToAnswersAndDrafts < ActiveRecord::Migration[8.1]
  def change
    add_column :answers, :photo_order, :json, null: false, default: []
    add_column :answer_drafts, :photo_order, :json, null: false, default: []
  end
end
