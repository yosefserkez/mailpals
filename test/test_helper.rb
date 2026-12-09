ENV["RAILS_ENV"] ||= "test"
require_relative "../config/environment"
require "rails/test_help"
Dir[File.expand_path("test_helpers/**/*.rb", __dir__)].each { |f| require f }

module ActiveSupport
  class TestCase
    # Run tests in parallel with specified workers
    parallelize(workers: :number_of_processors)

    # Issue callbacks query Solid Queue tables, which live in a separate
    # database in production. Give each test database a copy of them.
    parallelize_setup { |_worker| QueueSchemaTestHelper.load! }

    # Setup all fixtures in test/fixtures/*.yml for all tests in alphabetical order.
    fixtures :all

    include FactoryTestHelper
    include AdminEmailsTestHelper
  end
end

QueueSchemaTestHelper.load!

class ActionDispatch::IntegrationTest
  include SessionTestHelper
end
