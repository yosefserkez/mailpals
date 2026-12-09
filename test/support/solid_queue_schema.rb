module SolidQueueSchema
  def self.load!
    return if ActiveRecord::Base.connection.table_exists?("solid_queue_jobs")

    ActiveRecord::Schema.verbose = false
    load Rails.root.join("db/queue_schema.rb")
  end
end
