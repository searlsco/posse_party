class ExpireCrosspostsJob < ApplicationJob
  queue_as :default
  limits_concurrency to: 1, key: :global

  def perform
    # One per account every 15 minutes stays below Threads' 100 deletions per day.
    expires = ExpiresCrossposts.new
    Account.where(active: true, auto_delete_crossposts: true).find_each do |account|
      expires.expire_next(account)
    end
  end
end
