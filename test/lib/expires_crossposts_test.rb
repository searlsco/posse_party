require "test_helper"

class ExpiresCrosspostsTest < ActiveSupport::TestCase
  def setup
    @account = accounts(:admin_x_account)
    @crosspost = posts(:admin_post).crossposts.create!(account: @account, status: "published", remote_id: "123",
      url: "https://x.com/test/status/123", published_at: Now.ago(29.days))
  end

  def test_off_by_default_with_a_read_only_preview
    assert_equal [@crosspost], ExpiresCrossposts.new.candidates(@account)
    run_job
    assert_predicate @crosspost.reload, :published?
    assert_nil @crosspost.retry_deletion_at
  end

  def test_skips_recent_manual_unpublished_and_protected_posts
    policy = ExpiresCrossposts.new
    @crosspost.update!(published_at: Now.ago(27.days))
    assert_empty policy.candidates(@account)
    @crosspost.update!(published_at: Now.ago(29.days), keep_forever: true)
    assert_empty policy.candidates(@account)
    @crosspost.update!(keep_forever: false, status: "failed")
    assert_empty policy.candidates(@account)
    MarksCrosspostPublished.new.mark(@crosspost, "https://x.com/test/status/456")
    @crosspost.update!(published_at: Now.ago(29.days))
    assert_empty policy.candidates(@account)
  end

  def test_disabled_accounts_and_paused_users_are_skipped
    @account.update!(auto_delete_crossposts: true, active: false)
    run_job
    assert_nil @crosspost.reload.retry_deletion_at
    @account.update!(active: true)
    @account.user.update!(allow_automatic_syndication: false)
    run_job
    assert_nil @crosspost.reload.retry_deletion_at
    assert_predicate @crosspost, :published?
  end

  def test_only_deletes_the_oldest_crosspost_and_keeps_local_history
    @account.update!(auto_delete_crossposts: true)
    newer = posts(:admin_post_without_crossposts).crossposts.create!(account: @account,
      status: "published", published_at: Now.ago(28.days), remote_id: "456")
    run_job
    assert_equal "deleted", @crosspost.reload.status
    assert_not_nil @crosspost.remote_deleted_at
    assert_nil @crosspost.url
    assert_equal "123", @crosspost.remote_id
    assert_predicate newer.reload, :published?
    assert_equal [newer], ExpiresCrossposts.new.candidates(@account)
  end

  def test_keeps_at_the_like_threshold
    @account.update!(auto_delete_crossposts: true, keep_if_likes: 2)
    run_job
    assert_predicate @crosspost.reload, :keep_forever?
    assert_predicate @crosspost, :published?
  end

  def test_keeps_at_the_repost_threshold
    @account.update!(auto_delete_crossposts: true, keep_if_reposts: 1)
    run_job
    assert_predicate @crosspost.reload, :keep_forever?
  end

  def test_incomplete_metrics_defer_deletion
    @account.update!(auto_delete_crossposts: true)
    @crosspost.update!(remote_id: "456")
    run_job
    assert_predicate @crosspost.reload, :published?
    assert_operator @crosspost.retry_deletion_at, :>, Now.time
    assert_empty ExpiresCrossposts.new.candidates(@account)
    assert_includes @account.user.notifications.last.text, "Could not verify engagement"
  end

  def test_ignores_a_missing_count_when_its_threshold_is_blank
    @account.update!(auto_delete_crossposts: true, keep_if_reposts: nil)
    @crosspost.update!(remote_id: "456")
    run_job
    assert_equal "deleted", @crosspost.reload.status
  end

  def test_failed_delete_does_not_remove_the_url
    @account.update!(auto_delete_crossposts: true, keep_if_likes: nil, keep_if_reposts: nil)
    @crosspost.update!(remote_id: "789")
    run_job
    assert_predicate @crosspost.reload, :published?
    assert_not_nil @crosspost.url
    assert_not_nil @crosspost.retry_deletion_at
    assert_includes @account.user.notifications.last.text, "X::Forbidden"
  end

  def test_bluesky
    accounts(:admin_bsky_account).update!(auto_delete_crossposts: true)
    @crosspost = crossposts(:admin_bsky_crosspost)
    @crosspost.update!(status: "published", published_at: Now.ago(29.days),
      remote_id: "at://did:plc:test/app.bsky.feed.post/abc")
    run_job
    assert_equal "deleted", @crosspost.reload.status
  end

  def test_mastodon
    @crosspost.update!(account: New.create(Account, user: @account.user, platform_tag: "mastodon",
      credentials: {base_url: "https://social.example", access_token: "test"}, auto_delete_crossposts: true),
      url: "https://social.example/@tester/123")
    run_job
    assert_equal "deleted", @crosspost.reload.status
  end

  def test_threads
    @crosspost.update!(account: New.create(Account, user: @account.user, platform_tag: "threads",
      credentials: {access_token: "test"}, auto_delete_crossposts: true))
    run_job
    assert_equal "deleted", @crosspost.reload.status
  end

  def test_linkedin_uses_only_age
    account = accounts(:user_linkedin_account)
    account.update!(auto_delete_crossposts: true)
    @crosspost.update!(account: account, post: posts(:user_post), remote_id: "urn:li:share:123")
    run_job
    assert_equal "deleted", @crosspost.reload.status
  end

  def test_unsupported_accounts_are_ignored_even_if_enabled
    account = accounts(:user_youtube_account)
    account.update!(auto_delete_crossposts: true)
    @crosspost.update!(account: account, post: posts(:user_post))
    run_job
    assert_predicate @crosspost.reload, :published?
    assert_nil @crosspost.retry_deletion_at
  end

  private

  def run_job
    perfect_vcr_match("crosspost_retention", except: [:headers]) { ExpireCrosspostsJob.perform_now }
  end
end
