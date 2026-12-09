module QueueSchemaTestHelper
  def self.load!
    return if ActiveRecord::Base.connection.table_exists?("solid_queue_jobs")

    ActiveRecord::Migration.suppress_messages do
      load Rails.root.join("db/queue_schema.rb")
    end
  end
end
