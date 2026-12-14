ENV["RAILS_ENV"] ||= "test"
require_relative "../config/environment"
require "rails/test_help"
require_relative "support/admin_emails_test_helper"
require_relative "support/factory_helpers"
require_relative "support/form_guard_test_helper"
require_relative "support/mailer_assertions"
require_relative "support/solid_queue_schema"
require_relative "support/stub_helpers"
require_relative "support/web_push_test_helper"

# Issue callbacks query SolidQueue::Job directly (Issue#jobs_for_issue). The test env
# has no separate queue database, so load the Solid Queue tables into the test DB.
SolidQueueSchema.load!

module ActiveSupport
  class TestCase
    # Run tests in parallel with specified workers
    parallelize(workers: :number_of_processors)

    parallelize_setup do |_worker|
      SolidQueueSchema.load!
    end

    # Setup all fixtures in test/fixtures/*.yml for all tests in alphabetical order.
    fixtures :all

    include ActiveJob::TestHelper
    include ActionMailer::TestHelper
    include FactoryHelpers
    include AdminEmailsTestHelper
    include StubHelpers
    include WebPushTestHelper

    # The cache backs rate_limit counters and abuse alert flags. Start each test clean.
    # Only mailer and integration tests clear sent mail by default, so clear it here too:
    # a deliver_now in one test otherwise leaks into later tests in the same worker.
    setup do
      Rails.cache.clear
      ActionMailer::Base.deliveries.clear
      notify_inline
    end

    # A NotificationJob queued without a wait runs at once (Notifier.deliver_later), so
    # a test sees the email or push it chose, not the job. Call queue_notifications to
    # see the job itself.
    def notify_inline
      queue_adapter.perform_enqueued_jobs = true
      queue_adapter.perform_enqueued_at_jobs = false
      queue_adapter.filter = [ NotificationJob ]
    end

    def queue_notifications
      queue_adapter.perform_enqueued_jobs = false
      queue_adapter.filter = nil
    end
  end
end

module ActionDispatch
  class IntegrationTest
    prepend FormGuardTestHelper
    TEST_PASSWORD = "password123".freeze

    def sign_in_as(user, password: TEST_PASSWORD)
      # Literal path: after a request into the /jobs engine, route helpers carry its prefix.
      post "/sign_in", params: { email: user.email, password: password }
      assert_response :redirect
      assert cookies[:session_token].present?, "expected a session cookie after sign in"
      user
    end
  end
end
