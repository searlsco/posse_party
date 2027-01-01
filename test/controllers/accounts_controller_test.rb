require "test_helper"

class AccountsControllerTest < ActionDispatch::IntegrationTest
  def test_retention_is_opt_in_and_previews_old_crossposts
    login_as(users(:user))
    account = accounts(:user_x_account)
    crosspost = posts(:user_post).crossposts.create!(account:, status: "published", remote_id: "123", published_at: Now.ago(30.days))

    get edit_account_path(account)
    assert_select "#account_auto_delete_crossposts:not([checked])"
    assert_select "a[href=?]", crosspost_path(crosspost)

    perfect_vcr_match("x_shot", except: [:headers]) do
      patch account_path(account), params: {account: {auto_delete_crossposts: "1", delete_after_days: "31", keep_if_likes: "", keep_if_reposts: "10"}}
    end
    assert_predicate account.reload, :auto_delete_crossposts?
    assert_nil account.keep_if_likes
    assert_equal 10, account.keep_if_reposts
    follow_redirect!
    assert_select "a[href=?]", crosspost_path(crosspost), count: 0
  end

  def test_threads_requires_delete_and_insights_permissions_before_enabling
    login_as(users(:user))
    account = New.create(Account, user: users(:user), platform_tag: "threads", credentials: {access_token: "publish-only"})
    perfect_vcr_match("deletion_permissions", except: [:headers]) do
      patch account_path(account), params: {account: {auto_delete_crossposts: "1"}}
    end
    assert_response :unprocessable_content
    refute_predicate account.reload, :auto_delete_crossposts?
    assert_includes flash[:alert], "threads_delete"
    assert_includes flash[:alert], "threads_manage_insights"
    assert_select "#account_auto_delete_crossposts:not([checked])"
    assert_select "details[open]", /User Token Generator/
  end

  def test_threads_checks_the_replacement_token_and_only_requires_insights_for_thresholds
    login_as(users(:user))
    account = New.create(Account, user: users(:user), platform_tag: "threads", credentials: {access_token: "publish-only"})
    perfect_vcr_match("deletion_permissions", except: [:headers]) do
      patch account_path(account), params: {account: {auto_delete_crossposts: "1", keep_if_likes: "", keep_if_reposts: ""},
                                            account_credentials: {access_token: "delete-only"}}
    end
    assert_predicate account.reload, :auto_delete_crossposts?
    perfect_vcr_match("deletion_permissions", except: [:headers]) do
      patch account_path(account), params: {account: {keep_if_likes: "5"}}
    end
    assert_response :unprocessable_content
    assert_includes flash[:alert], "threads_manage_insights"
    assert_nil account.reload.keep_if_likes
  end

  def test_an_unverifiable_token_cannot_enable_deletion_but_can_disable_it
    login_as(users(:user))
    account = New.create(Account, user: users(:user), platform_tag: "threads", credentials: {access_token: "invalid"})
    perfect_vcr_match("deletion_permissions", except: [:headers]) do
      patch account_path(account), params: {account: {auto_delete_crossposts: "1"}}
      assert_response :unprocessable_content
      refute_predicate account.reload, :auto_delete_crossposts?
      assert_includes flash[:alert], "Threads"
      refute_includes flash[:alert], "secret-token"
      account.update!(auto_delete_crossposts: true)
      patch account_path(account), params: {account: {auto_delete_crossposts: "0"}}
    end
    assert_redirected_to edit_account_path(account)
    refute_predicate account.reload, :auto_delete_crossposts?
  end

  def test_mastodon_requires_read_access_for_engagement_and_accepts_broad_scopes
    login_as(users(:user))
    account = New.create(Account, user: users(:user), platform_tag: "mastodon",
      credentials: {base_url: "https://write.example", access_token: "test"})
    perfect_vcr_match("deletion_permissions", except: [:headers]) do
      patch account_path(account), params: {account: {auto_delete_crossposts: "1"}}
      assert_response :unprocessable_content
      assert_includes flash[:alert], "read:statuses"
      assert_select "details[open]", /Regenerate access token/
      refute_predicate account.reload, :auto_delete_crossposts?
      patch account_path(account), params: {account: {auto_delete_crossposts: "1"},
                                            account_credentials: {base_url: "https://readwrite.example", access_token: "updated"}}
    end
    assert_predicate account.reload, :auto_delete_crossposts?
  end

  def test_linkedin_requires_member_social_permission
    login_as(users(:user))
    account = accounts(:user_linkedin_account)
    perfect_vcr_match("deletion_permissions", except: [:headers]) do
      patch account_path(account), params: {account: {auto_delete_crossposts: "1"}}
    end
    assert_response :unprocessable_content
    assert_includes flash[:alert], "w_member_social"
    assert_select "details[open]", /Renew Credentials/
    refute_predicate account.reload, :auto_delete_crossposts?
    perfect_vcr_match("crosspost_retention", except: [:headers]) do
      patch account_path(account), params: {account: {auto_delete_crossposts: "1"}}
    end
    assert_predicate account.reload, :auto_delete_crossposts?
  end

  def test_read_only_x_tokens_cannot_enable_deletion
    login_as(users(:user))
    account = accounts(:user_x_account)
    perfect_vcr_match("deletion_permissions", except: [:headers]) do
      patch account_path(account), params: {account: {auto_delete_crossposts: "1", keep_if_likes: "", keep_if_reposts: ""}}
    end
    assert_response :unprocessable_content
    assert_includes flash[:alert], "missing Read and write access"
    assert_select "details[open]", /Access Token Secret/
    refute_predicate account.reload, :auto_delete_crossposts?
  end

  def test_bluesky_requires_a_working_app_password
    login_as(users(:admin))
    account = accounts(:admin_bsky_account)
    perfect_vcr_match("deletion_permissions", except: [:headers]) do
      patch account_path(account), params: {account: {auto_delete_crossposts: "1"}}
    end
    assert_response :unprocessable_content
    assert_includes flash[:alert], "app password"
    assert_select "details[open]", /App passwords/
    refute_predicate account.reload, :auto_delete_crossposts?
    perfect_vcr_match("crosspost_retention", except: [:headers]) do
      patch account_path(account), params: {account: {auto_delete_crossposts: "1"}}
    end
    assert_predicate account.reload, :auto_delete_crossposts?
  end

  def test_mastodon_write_access_is_enough_for_age_only_deletion
    login_as(users(:user))
    account = New.create(Account, user: users(:user), platform_tag: "mastodon",
      credentials: {base_url: "https://write.example", access_token: "test"})
    perfect_vcr_match("deletion_permissions", except: [:headers]) do
      patch account_path(account), params: {account: {auto_delete_crossposts: "1", keep_if_likes: "", keep_if_reposts: ""}}
    end
    assert_predicate account.reload, :auto_delete_crossposts?
    perfect_vcr_match("deletion_permissions", except: [:headers]) do
      patch account_path(account), params: {account: {keep_if_reposts: "5"}}
    end
    assert_response :unprocessable_content
    assert_includes flash[:alert], "read:statuses"
    assert_nil account.reload.keep_if_reposts
  end

  def test_deletion_requirements_are_visible_before_opening_the_guide
    login_as(users(:admin))
    get edit_account_path(accounts(:admin_bsky_account))
    assert_select "fieldset > p", /app password/
    login_as(users(:user))
    get edit_account_path(accounts(:user_linkedin_account))
    assert_select "fieldset > p code", "w_member_social"
    get edit_account_path(accounts(:user_x_account))
    assert_select "fieldset > p", /Read and write/
  end

  def test_retention_fields_follow_platform_support
    login_as(users(:user))
    get edit_account_path(accounts(:user_linkedin_account))
    assert_select "#account_delete_after_days"
    assert_select "#account_keep_if_likes", count: 0
    get edit_account_path(accounts(:user_youtube_account))
    assert_select "#account_auto_delete_crossposts", count: 0
  end

  def test_rejects_immediate_deletion
    login_as(users(:user))
    account = accounts(:user_x_account)
    patch account_path(account), params: {account: {auto_delete_crossposts: "1", delete_after_days: "0"}}
    assert_response :unprocessable_content
    refute_predicate account.reload, :auto_delete_crossposts?
  end

  def test_creating_account_seeds_skipped_crossposts_for_existing_posts
    user = users(:user)
    post = posts(:user_post)
    post.update!(crossposts_created_at: Now.time)
    login_as(user)

    post accounts_path, params: {account: {platform_tag: "test", label: "Test Account", manually_create_crossposts: false}}

    new_account = user.accounts.order(:created_at).last
    crosspost = Crosspost.find_by(account: new_account, post:)
    assert_redirected_to accounts_path
    assert_not_nil crosspost
    assert_equal "skipped", crosspost.status
  end

  def test_renew_credentials_redirects_to_provider_url
    user = users(:user)
    login_as(user)
    account = accounts(:user_linkedin_account)

    get renew_credentials_account_path(account)

    assert_response :redirect
    reloaded_account = account.reload
    confirm_redirect = URI.parse(response.location)
    params = Rack::Utils.parse_query(confirm_redirect.query)
    assert_equal "www.linkedin.com", confirm_redirect.host
    assert_equal reloaded_account.credentials["renewal_oauth_state"], params["state"]
    assert_match(/\A[a-f0-9]{32}\z/, reloaded_account.credentials["renewal_oauth_state"])
  end

  def test_renew_credentials_rejects_nonrenewable_account
    user = users(:user)
    login_as(user)
    account = accounts(:user_x_account)

    get renew_credentials_account_path(account)

    assert_redirected_to accounts_path
    assert_equal "Credential renewal unsupported for X (Twitter)", flash[:alert]
  end

  def test_update_clears_disabled_feed_ids_when_param_missing
    user = users(:user)
    login_as(user)
    account = accounts(:user_x_account)
    feed_id = feeds(:user_feed).id
    account.update!(disabled_feed_ids: [feed_id])

    patch account_path(account), params: {account: {label: account.label}}

    assert_redirected_to edit_account_path(account)
    assert_equal [], account.reload.disabled_feed_ids
  end

  def test_update_filters_out_foreign_disabled_feed_ids
    user = users(:user)
    login_as(user)
    account = accounts(:user_x_account)
    own_id = feeds(:user_feed).id
    foreign_id = feeds(:admin_feed).id

    patch account_path(account), params: {account: {label: account.label, disabled_feed_ids: [own_id, foreign_id]}}

    assert_redirected_to edit_account_path(account)
    assert_equal [own_id], account.reload.disabled_feed_ids
  end

  def test_update_with_malformed_disabled_feed_ids_clears_list
    user = users(:user)
    login_as(user)
    account = accounts(:user_x_account)
    own_id = feeds(:user_feed).id
    account.update!(disabled_feed_ids: [own_id])

    # Malformed shape: string instead of array; should default to [] and clear
    patch account_path(account), params: {account: {label: account.label, disabled_feed_ids: "not-an-array"}}

    assert_redirected_to edit_account_path(account)
    assert_equal [], account.reload.disabled_feed_ids
  end

  def test_create_filters_out_foreign_disabled_feed_ids
    user = users(:user)
    login_as(user)
    own_id = feeds(:user_feed).id
    foreign_id = feeds(:admin_feed).id

    post accounts_path, params: {account: {platform_tag: "test", label: "Has Filters", disabled_feed_ids: [own_id, foreign_id]}}

    created = user.accounts.order(:created_at).last
    assert_redirected_to accounts_path
    assert_equal [own_id], created.disabled_feed_ids
  end

  def test_create_with_invalid_credentials_json_returns_error
    user = users(:user)
    login_as(user)

    post accounts_path, params: {account: {platform_tag: "test", label: "Cred JSON", credentials: "{not json"}}

    assert_response :unprocessable_content
    assert_includes flash[:alert], "Invalid JSON"
  end
end
