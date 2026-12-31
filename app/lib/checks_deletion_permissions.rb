class ChecksDeletionPermissions
  def check(account)
    engagement = account.keep_if_likes || account.keep_if_reposts
    required = case account.platform_tag
    when "threads"
      ["threads_basic", "threads_delete", ("threads_manage_insights" if engagement)].compact
    when "mastodon"
      ["write:statuses", ("read:statuses" if engagement)].compact
    when "linkedin" then ["w_member_social"]
    when "x" then ["Read and write access"]
    when "bsky" then ["app password"]
    else return Outcome.failure("This platform does not support automatic deletion.")
    end

    granted = account.platform.deletion_permissions(account)
    return unverifiable(account, required) unless granted.is_a?(Array)

    missing = required - granted
    return Outcome.success if missing.empty?

    Outcome.failure("Your #{account.platform_label} token is missing #{missing.to_sentence(last_word_connector: " and ")}.", :missing_permissions)
  rescue Platforms::Base::InvalidToken, Bskyrb::UnauthorizedError
    rejected_credentials(account)
  rescue
    # Provider errors can contain tokens, request headers or client secrets.
    unverifiable(account, required)
  end

  def rejected_credentials(account)
    if account.platform_tag == "bsky"
      Outcome.failure("Bluesky rejected the app password. Check the account email and generate a new app password.", :missing_permissions)
    else
      Outcome.failure("#{account.platform_label} rejected the access token. Generate a new token and try again.", :missing_permissions)
    end
  end

  private

  def unverifiable(account, required)
    Outcome.failure("Could not verify #{account.platform_label} permissions. Check #{required.to_sentence(last_word_connector: " and ")} and try again.")
  end
end
