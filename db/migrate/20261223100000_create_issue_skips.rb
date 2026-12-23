# "Not this time": a member sits out one issue (IssueSkip).
class CreateIssueSkips < ActiveRecord::Migration[8.1]
  def change
    create_table :issue_skips do |t|
      t.references :member, null: false, foreign_key: { on_delete: :cascade }, index: false
      t.references :issue, null: false, foreign_key: { on_delete: :cascade }
      t.timestamps
    end
    add_index :issue_skips, [ :member_id, :issue_id ], unique: true
  end
end
