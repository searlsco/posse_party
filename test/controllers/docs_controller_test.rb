require "test_helper"

class DocsControllerTest < ActionDispatch::IntegrationTest
  self.fixture_table_names = []

  def test_documentation_home
    get docs_path

    assert_redirected_to "https://posseparty.com/docs/"
  end

  def test_platform_setup_guide
    get doc_path("bsky-account-setup")

    assert_redirected_to "https://posseparty.com/docs/account_setup/bsky/"
  end

  def test_feed_reference
    get doc_path("feed")

    assert_redirected_to "https://posseparty.com/docs/feed/"
  end
end
