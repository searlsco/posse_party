class ExpiresCrossposts
  def initialize
    @notifies_user = NotifiesUser.new
    @checks_deletion_permissions = ChecksDeletionPermissions.new
  end

  def candidates(account)
    account.crossposts.where(status: "published", keep_forever: false, remote_deleted_at: nil,
      published_at: ..Now.ago(account.delete_after_days.days))
      .where.not(remote_id: [nil, ""])
      .where("retry_deletion_at IS NULL OR retry_deletion_at <= ?", Now.time)
      .order(:published_at, :id)
  end

  def expire_next(account)
    account.with_lock do
      return unless account.active? && account.auto_delete_crossposts? && account.user.allow_automatic_syndication?
      return unless (api = account.platform).respond_to?(:delete_post)
      return unless (crosspost = candidates(account).lock.first)

      result = expire(crosspost, api)
      handle_failure(account, crosspost, result) if result.failure?
      result
    end
  end

  private

  def handle_failure(account, crosspost, result)
    # X and Bluesky report credential failures directly on the original request.
    permissions = @checks_deletion_permissions.check(account) if %w[threads mastodon linkedin].include?(account.platform_tag)
    missing = result.error == :missing_permissions || permissions&.error == :missing_permissions
    if missing
      account.update!(auto_delete_crossposts: false)
      next_step = "Open the account below, follow ‘Update permissions’ and enable automatic deletion again."
    else
      crosspost.update!(retry_deletion_at: Now.from_now(1.day))
      next_step = "Will retry in a day."
    end
    @notifies_user.notify(user: account.user, severity: "warn", badge: missing,
      title: missing ? "Automatic deletion turned off for #{account.label}" : "Could not expire crosspost on #{account.label}",
      text: [result.message, permissions&.message, next_step].compact.join(" "),
      refs: [{"model" => "Account", "id" => account.id}, {"model" => "Crosspost", "id" => crosspost.id}])
  end

  def expire(crosspost, api)
    account = crosspost.account
    thresholds = {likes: account.keep_if_likes, reposts: account.keep_if_reposts}.compact
    if api.respond_to?(:engagement) && thresholds.any?
      counts = api.engagement(crosspost)
      return mark_deleted(crosspost) if counts&.missing?
      return Outcome.failure("Could not verify engagement (#{counts.error}).") if counts&.error
      unless counts && thresholds.keys.all? { |key| counts[key].is_a?(Integer) && counts[key] >= 0 }
        return Outcome.failure("Could not verify engagement.")
      end

      if thresholds.any? { |key, minimum| counts[key] >= minimum }
        crosspost.update!(keep_forever: true)
        return Outcome.success("Kept popular crosspost")
      end
    end

    result = api.delete_post(crosspost)
    result.success? ? mark_deleted(crosspost) : result
  rescue X::Forbidden, X::Unauthorized => e
    if Platforms::X.invalid_token?(e.response)
      @checks_deletion_permissions.rejected_credentials(account)
    elsif e.response["x-access-level"] == "read"
      Outcome.failure("Your X token needs Read and write access.", :missing_permissions)
    else
      Outcome.failure("X rejected the request (#{e.class}). Check Read and write access under ‘Update permissions’.")
    end
  rescue Bskyrb::UnauthorizedError
    @checks_deletion_permissions.rejected_credentials(account)
  rescue => e
    # API errors can include credentials in the request URL or headers.
    Outcome.failure("Platform request failed (#{e.class}).")
  end

  def mark_deleted(crosspost)
    crosspost.update!(status: "deleted", remote_deleted_at: Now.time, retry_deletion_at: nil, url: nil)
    Outcome.success
  end
end
