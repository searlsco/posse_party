class ExpiresCrossposts
  def initialize
    @notifies_user = NotifiesUser.new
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
      if result.failure?
        crosspost.update!(retry_deletion_at: Now.from_now(1.day))
        @notifies_user.notify(user: account.user, severity: "warn", title: "Could not expire crosspost on #{account.label}",
          text: "#{result.message} Will retry in a day.", refs: [{"model" => "Crosspost", "id" => crosspost.id}])
      end
      result
    end
  end

  private

  def expire(crosspost, api)
    account = crosspost.account
    thresholds = {likes: account.keep_if_likes, reposts: account.keep_if_reposts}.compact
    if api.respond_to?(:engagement) && thresholds.any?
      counts = api.engagement(crosspost)
      unless counts && thresholds.keys.all? { |key| counts[key].is_a?(Integer) && counts[key] >= 0 }
        return Outcome.failure("Could not verify engagement.")
      end

      if thresholds.any? { |key, minimum| counts[key] >= minimum }
        crosspost.update!(keep_forever: true)
        return Outcome.success("Kept popular crosspost")
      end
    end

    api.delete_post(crosspost).tap do |result|
      if result.success?
        crosspost.update!(status: "deleted", remote_deleted_at: Now.time, retry_deletion_at: nil, url: nil)
      end
    end
  rescue => e
    # API errors can include credentials in the request URL or headers.
    Outcome.failure("Platform request failed (#{e.class}).")
  end
end
