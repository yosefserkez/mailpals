# Where a person came from when they signed up (SignupSource). Nil for everyone before this.
class AddSignupSourceToUsers < ActiveRecord::Migration[8.1]
  def change
    add_column :users, :signup_source, :string
    add_column :users, :signup_page, :string
  end
end
