require "test_helper"

# Capybara 3.40 resets Chrome with Storage.clearDataForOrigin and origin "*", which
# Chrome 159 rejects ("* is not a valid URL"). Clear the cookies instead: that's all
# the reset needs between tests. Drop this once Capybara fixes it.
module ChromeResetFix
  private

  def execute_cdp(cmd, params = {})
    return super("Network.clearBrowserCookies") if cmd == "Storage.clearDataForOrigin" && params[:origin] == "*"

    super
  end
end
Capybara::Selenium::Driver::ChromeDriver.prepend(ChromeResetFix)

class ApplicationSystemTestCase < ActionDispatch::SystemTestCase
  driven_by :selenium, using: :headless_chrome, screen_size: [ 1400, 1400 ]
end
