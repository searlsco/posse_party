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
    assert_predicate @account.reload, :auto_delete_crossposts?
    assert_includes @account.user.notifications.last.text, "X::Forbidden"
  end

  def test_x_read_only_access_stops_deletion_even_without_thresholds
    @account.update!(auto_delete_crossposts: true, keep_if_likes: nil, keep_if_reposts: nil)
    @crosspost.update!(remote_id: "790")
    run_job
    assert_deletion_stopped(@account, @crosspost, "Read and write")
  end

  def test_x_revoked_token_stops_deletion_during_engagement_check
    @account.update!(auto_delete_crossposts: true)
    @crosspost.update!(remote_id: "791")
    run_job
    assert_deletion_stopped(@account, @crosspost, "access token")
  end

  def test_bluesky_rejected_app_password_stops_deletion
    account = accounts(:admin_bsky_account)
    account.update!(auto_delete_crossposts: true, keep_if_likes: nil, keep_if_reposts: nil)
    crosspost = crossposts(:admin_bsky_crosspost)
    crosspost.update!(status: "published", published_at: Now.ago(29.days),
      remote_id: "at://did:plc:test/app.bsky.feed.post/abc")
    perfect_vcr_match("deletion_permissions", except: [:headers]) { ExpireCrosspostsJob.perform_now }
    assert_deletion_stopped(account, crosspost, "app password")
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

  def test_mastodon_reconciles_an_authenticated_missing_status
    @crosspost.update!(account: New.create(Account, user: @account.user, platform_tag: "mastodon",
      credentials: {base_url: "https://social.example", access_token: "test"}, auto_delete_crossposts: true),
      url: "https://social.example/@tester/456", remote_id: "456", retry_deletion_at: Now.ago(1.hour))
    assert_no_difference("Notification.count") { run_job }
    assert_equal "deleted", @crosspost.reload.status
    assert_nil @crosspost.retry_deletion_at
    assert_nil @crosspost.url
  end

  def test_a_private_mastodon_status_with_a_different_owner_is_not_marked_deleted
    @crosspost.update!(account: New.create(Account, user: @account.user, platform_tag: "mastodon",
      credentials: {base_url: "https://social.example", access_token: "test"}, auto_delete_crossposts: true),
      url: "https://social.example/@another/456", remote_id: "456")
    run_job
    assert_predicate @crosspost.reload, :published?
    assert_not_nil @crosspost.retry_deletion_at
    assert_predicate @crosspost.account, :auto_delete_crossposts?
  end

  def test_mastodon_anonymous_not_found_and_authenticated_forbidden_warns_about_the_missing_scope
    account = New.create(Account, user: @account.user, platform_tag: "mastodon",
      credentials: {base_url: "https://write.example", access_token: "test"}, auto_delete_crossposts: true)
    @crosspost.update!(account:, url: "https://write.example/@tester/123")
    run_job
    assert_predicate @crosspost.reload, :published?
    refute_predicate account.reload, :auto_delete_crossposts?
    assert_includes account.user.notifications.last.text, "read:statuses"
  end

  def test_an_empty_bluesky_feed_requires_confirmation_from_the_repository
    accounts(:admin_bsky_account).update!(auto_delete_crossposts: true)
    crosspost = crossposts(:admin_bsky_crosspost)
    crosspost.update!(status: "published", published_at: Now.ago(29.days),
      remote_id: "at://did:plc:test/app.bsky.feed.post/gone")
    assert_no_difference("Notification.count") { run_job }
    assert_equal "deleted", crosspost.reload.status
    assert_not_nil crosspost.remote_deleted_at
  end

  def test_an_unindexed_bluesky_post_is_not_deleted
    accounts(:admin_bsky_account).update!(auto_delete_crossposts: true)
    crosspost = crossposts(:admin_bsky_crosspost)
    crosspost.update!(status: "published", published_at: Now.ago(29.days),
      remote_id: "at://did:plc:test/app.bsky.feed.post/unindexed")
    run_job
    assert_predicate crosspost.reload, :published?
    assert_not_nil crosspost.retry_deletion_at
    assert_includes @account.user.notifications.last.text, "Could not verify engagement"
  end

  def test_threads
    @crosspost.update!(account: New.create(Account, user: @account.user, platform_tag: "threads",
      credentials: {access_token: "test"}, auto_delete_crossposts: true))
    run_job
    assert_equal "deleted", @crosspost.reload.status
  end

  def test_missing_threads_permission_stops_repeated_warnings_without_disabling_publishing
    account = New.create(Account, user: @account.user, platform_tag: "threads", credentials: {access_token: "publish-only"},
      auto_delete_crossposts: true, keep_if_likes: nil, keep_if_reposts: nil)
    @crosspost.update!(account:)
    assert_difference("Notification.count", 1) do
      run_job
      run_job
    end
    refute_predicate account.reload, :auto_delete_crossposts?
    assert_predicate account, :active?
    assert_predicate @crosspost.reload, :published?
    assert_nil @crosspost.retry_deletion_at
    notification = account.user.notifications.last
    assert_includes notification.text, "threads_delete"
    refute_includes notification.text, "threads_manage_insights"
    refute_includes notification.text, "secret-token"
    assert_includes notification.refs, {"model" => "Account", "id" => account.id}
  end

  def test_threads_does_not_treat_inaccessible_posts_as_deleted
    account = New.create(Account, user: @account.user, platform_tag: "threads", credentials: {access_token: "permitted"},
      auto_delete_crossposts: true, keep_if_likes: nil, keep_if_reposts: nil)
    @crosspost.update!(account:)
    run_job
    assert_predicate account.reload, :auto_delete_crossposts?
    assert_predicate @crosspost.reload, :published?
    assert_not_nil @crosspost.retry_deletion_at
    assert_includes account.user.notifications.last.text, "100/33"
    refute_includes account.user.notifications.last.text, "secret-token"
  end

  def test_linkedin_uses_only_age
    account = accounts(:user_linkedin_account)
    account.update!(auto_delete_crossposts: true)
    @crosspost.update!(account: account, post: posts(:user_post), remote_id: "urn:li:share:123")
    run_job
    assert_equal "deleted", @crosspost.reload.status
  end

  def test_linkedin_reports_the_http_status_without_leaking_credentials
    account = accounts(:user_linkedin_account)
    account.update!(auto_delete_crossposts: true)
    @crosspost.update!(account: account, post: posts(:user_post), remote_id: "urn:li:share:456")
    run_job
    assert_predicate @crosspost.reload, :published?
    assert_not_nil @crosspost.retry_deletion_at
    assert_includes account.user.notifications.last.text, "HTTP 403"
    refute_includes account.user.notifications.last.text, "linkedin-access-token"
  end

  def test_unsupported_accounts_are_ignored_even_if_enabled
    account = accounts(:user_youtube_account)
    account.update!(auto_delete_crossposts: true)
    @crosspost.update!(account: account, post: posts(:user_post))
    run_job
    assert_predicate @crosspost.reload, :published?
    assert_nil @crosspost.retry_deletion_at
  end

  def test_inactive_linkedin_token_stops_deletion
    account = accounts(:user_linkedin_account)
    account.update!(auto_delete_crossposts: true, credentials: account.credentials.merge("access_token" => "expired"))
    @crosspost.update!(account:, post: posts(:user_post), remote_id: "urn:li:share:456")
    run_job
    assert_deletion_stopped(account, @crosspost, "access token")
  end

  def test_invalid_mastodon_token_stops_deletion
    account = New.create(Account, user: @account.user, platform_tag: "mastodon",
      credentials: {base_url: "https://expired.example", access_token: "expired"},
      auto_delete_crossposts: true, keep_if_likes: nil, keep_if_reposts: nil)
    @crosspost.update!(account:, url: "https://expired.example/@tester/123")
    run_job
    assert_deletion_stopped(account, @crosspost, "access token")
  end

  def test_expired_threads_token_stops_deletion
    account = New.create(Account, user: @account.user, platform_tag: "threads", credentials: {access_token: "expired"},
      auto_delete_crossposts: true, keep_if_likes: nil, keep_if_reposts: nil)
    @crosspost.update!(account:)
    run_job
    assert_deletion_stopped(account, @crosspost, "access token")
  end

  private

  def assert_deletion_stopped(account, crosspost, requirement)
    refute_predicate account.reload, :auto_delete_crossposts?
    assert_predicate account, :active?
    assert_predicate crosspost.reload, :published?
    assert_nil crosspost.retry_deletion_at
    notification = account.user.notifications.last
    assert_predicate notification, :badge?
    assert_includes notification.text, requirement
    assert_includes notification.text, "Update permissions"
    refute_includes notification.text, "secret-token"
  end

  def run_job
    perfect_vcr_match("crosspost_retention", except: [:headers]) { ExpireCrosspostsJob.perform_now }
  end
end
