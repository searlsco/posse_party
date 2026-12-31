module Platforms
  class Threads < Base
    TAG = "threads"
    LABEL = "Threads"
    API_BASE_URL = "https://graph.threads.net/v1.0/"

    REQUIRED_CREDENTIALS = %w[access_token].freeze

    POST_CONSTRAINTS = Constants::DEFAULT_POST_CONSTRAINTS.merge(
      character_limit: 500
    ).freeze

    DEFAULT_CROSSPOST_OPTIONS = Platforms::DEFAULT_CROSSPOST_OPTIONS.merge(
      attach_link: true
    ).freeze

    MEDIA_CONSTRAINTS = MediaConstraints.new(max_items: 20, mixable: true).freeze

    RENEWABLE = true
    IRRELEVANT_CONFIG_OPTIONS = [:append_url_label, :og_image].freeze

    def initialize
      @calls_threads_api = CallsThreadsApi.new
      @syndicates_threads_post = SyndicatesThreadsPost.new
      @renews_threads_access_token = RenewsThreadsAccessToken.new
      @finishes_threads_post = FinishesThreadsPost.new
    end

    def setup_docs_available?
      true
    end

    def publish!(crosspost, crosspost_config, crosspost_content)
      @syndicates_threads_post.syndicate!(crosspost, crosspost_config, crosspost_content.string)
    end

    def finishable?
      true
    end

    def finish!(crosspost)
      @finishes_threads_post.finish(crosspost)
    end

    def engagement(crosspost)
      result = @calls_threads_api.call(method: :get, path: "#{crosspost.remote_id}/insights",
        query: {metric: "likes,reposts", access_token: crosspost.account.credentials.fetch("access_token")})
      return unless result.success?

      metrics = result.data.fetch(:data).index_by { |metric| metric[:name] }
      Engagement.new(metrics.dig("likes", :values, 0, :value), metrics.dig("reposts", :values, 0, :value))
    end

    def delete_post(crosspost)
      result = @calls_threads_api.call(method: :delete, path: crosspost.remote_id,
        query: {access_token: crosspost.account.credentials.fetch("access_token")})
      deletion_outcome(result.success? && result.data[:success] == true && result.data[:deleted_id] == crosspost.remote_id)
    end

    def renew!(account)
      @renews_threads_access_token.renew!(account)
    end
  end
end
