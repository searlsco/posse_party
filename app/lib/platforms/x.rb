module Platforms
  class X < Base
    TAG = "x"
    LABEL = "X (Twitter)"

    REQUIRED_CREDENTIALS = %w[api_key access_token api_key_secret access_token_secret].freeze

    POST_CONSTRAINTS = Constants::DEFAULT_POST_CONSTRAINTS.merge(
      character_limit: 280,
      counter: TwitterText::Counter.new,
      hashtag_pattern: TwitterText::HASHTAG_PATTERN,
      url_pattern: TwitterText::URL_PATTERN
    ).freeze

    DEFAULT_CROSSPOST_OPTIONS = Platforms::DEFAULT_CROSSPOST_OPTIONS.merge(
      append_url: true,
      append_url_if_truncated: true,
      attach_link: false # not supported
    ).freeze

    MEDIA_CONSTRAINTS = MediaConstraints.new(max_images: 4, max_videos: 1, mixable: false).freeze

    IRRELEVANT_CONFIG_OPTIONS = [:append_url_label, :attach_link, :og_image].freeze
    EMBED_SUPPORTED = true

    def initialize
      @syndicates_x_post = SyndicatesXPost.new
    end

    def setup_docs_available?
      true
    end

    def publish!(crosspost, crosspost_config, crosspost_content)
      @syndicates_x_post.syndicate!(crosspost, crosspost_config, crosspost_content.string)
    end

    def self.client(account)
      ::X::Client.new(**account.credentials.slice(*REQUIRED_CREDENTIALS).symbolize_keys)
    end

    def deletion_permissions(account)
      # The X client returns only the body. The token's access level is in the headers.
      client = self.class.client(account)
      uri = URI.join(client.base_url, "users/me")
      response = HTTParty.get(uri, headers: client.authenticator.header(Net::HTTP::Get.new(uri)), timeout: 8)
      raise InvalidToken if self.class.invalid_token?(response)

      level = response.headers["x-access-level"]
      return unless response.success? && level.present?

      return [] if level == "read"

      ["Read and write access"] if level.start_with?("read-write")
    end

    def self.invalid_token?(response)
      response.code.to_i == 401 && (RelaxedJson.parse(response.body) in {errors: [{code: 89}, *]})
    end

    def engagement(crosspost)
      post = self.class.client(crosspost.account).get("tweets/#{crosspost.remote_id}?tweet.fields=public_metrics")["data"]
      if post&.dig("id") == crosspost.remote_id
        Engagement.new(post.dig("public_metrics", "like_count"), post.dig("public_metrics", "retweet_count"))
      end
    end

    def delete_post(crosspost)
      response = self.class.client(crosspost.account).delete("tweets/#{crosspost.remote_id}")
      deletion_outcome(response.dig("data", "deleted") == true)
    end

    def manual_compose_url(crosspost_content)
      "https://x.com/intent/tweet?text=#{CGI.escape(crosspost_content)}"
    end

    def embed_html(crosspost)
      return nil unless crosspost.status == "published" && crosspost.url.present?

      <<~HTML
        <blockquote class="twitter-tweet">
          <a href="#{crosspost.url}"></a>
        </blockquote>
        <script async src="https://platform.twitter.com/widgets.js" charset="utf-8"></script>
      HTML
    end
  end
end
