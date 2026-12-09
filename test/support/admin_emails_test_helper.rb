module AdminEmailsTestHelper
  # Runs the block with ADMIN_EMAILS set, restoring the previous value after.
  def with_admin_emails(value)
    previous = ENV["ADMIN_EMAILS"]
    ENV["ADMIN_EMAILS"] = value
    yield
  ensure
    ENV["ADMIN_EMAILS"] = previous
  end

  # Wraps a whole test class: every test runs with ADMIN_EMAILS set.
  def self.included(base)
    base.extend(ClassMethods) if base.respond_to?(:setup)
  end

  module ClassMethods
    def admin_emails(value)
      setup do
        @previous_admin_emails = ENV["ADMIN_EMAILS"]
        ENV["ADMIN_EMAILS"] = value
      end
      teardown { ENV["ADMIN_EMAILS"] = @previous_admin_emails }
    end
  end
end
