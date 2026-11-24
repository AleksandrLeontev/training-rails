require "test_helper"

class ApplicationSystemTestCase < ActionDispatch::SystemTestCase
  # По умолчанию — быстрый headless rack_test без браузера.
  # SHOW_BROWSER=1 bin/rails test test/system — откроет настоящий Chrome
  # и прокликает сценарий на глазах (Selenium Manager сам скачает chromedriver).
  if ENV["SHOW_BROWSER"].present?
    driven_by :selenium, using: :chrome, screen_size: [ 1400, 1400 ]
  else
    driven_by :rack_test
  end
end
