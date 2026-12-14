class CreateLinkPreviews < ActiveRecord::Migration[8.1]
  def change
    create_table :link_previews do |t|
      t.string :url, null: false
      t.string :status, null: false, default: "pending"
      t.string :title
      t.string :description
      t.string :site_name
      t.string :image_url
      t.datetime :fetched_at
      t.timestamps
    end
    add_index :link_previews, :url, unique: true
  end
end
