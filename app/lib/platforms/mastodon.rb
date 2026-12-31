module Platforms
  class Mastodon < Base
    TAG = "mastodon"
    LABEL = "Mastodon"

    REQUIRED_CREDENTIALS = %w[base_url access_token].freeze

    POST_CONSTRAINTS = Constants::DEFAULT_POST_CONSTRAINTS.merge(
      character_limit: 500,
      counter: CountsToot.new
      # This is not actually accurate b/c Mastodon only counts if a https? protocol is present and our pattern is optional, but the pattern ranges also aren't used for anything yet
    ).freeze

    DEFAULT_CROSSPOST_OPTIONS = Platforms::DEFAULT_CROSSPOST_OPTIONS.merge(
      append_url: true,
      append_url_if_truncated: true,
      attach_link: false # not supported
    ).freeze

    IRRELEVANT_CONFIG_OPTIONS = [:append_url_label, :attach_link, :og_image].freeze
    EMBED_SUPPORTED = true

    def initialize
      @syndicates_mastodon_post = SyndicatesMastodonPost.new
      @finishes_mastodon_post = FinishesMastodonPost.new
      @fetches_instance_limits = FetchesInstanceLimits.new
    end

    # Mastodon allows up to max_media_attachments images, or a single video, per the instance's configuration
    def media_constraints(account)
      MediaConstraints.new(
        max_images: @fetches_instance_limits.fetch(account.credentials["base_url"]).max_media_attachments,
        max_videos: 1,
        mixable: false
      )
    end

    def setup_docs_available?
      true
    end

    def publish!(crosspost, crosspost_config, crosspost_content)
      @syndicates_mastodon_post.syndicate!(crosspost, crosspost_config, crosspost_content.string)
    end

    def finishable?
      true
    end

    def finish!(crosspost)
      @finishes_mastodon_post.finish(crosspost)
    end

    def deletion_permissions(account)
      credentials = account.credentials
      response = HTTParty.get("#{credentials.fetch("base_url").chomp("/")}/oauth/token/info",
        headers: {"Authorization" => "Bearer #{credentials.fetch("access_token")}"}, timeout: 8, follow_redirects: false)
      raise InvalidToken if response.code == 401 && response["error"] == "invalid_token"
      return unless response.success? && response["scope"]

      scopes = Array(response["scope"]).join(" ").split
      %w[read:statuses write:statuses].select { |scope| scopes.include?(scope) || scopes.include?(scope.split(":").first) }
    end

    def engagement(crosspost)
      status = request_status(:get, crosspost)
      return Engagement.new(missing?: true) if status == :missing

      Engagement.new(status["favourites_count"], status["reblogs_count"]) if status
    end

    def delete_post(crosspost)
      deletion_outcome(request_status(:delete, crosspost))
    end

    def embed_html(crosspost)
      return nil unless crosspost.status == "published" && crosspost.url.present?

      # Mastodon embeds use an iframe
      <<~HTML
        <iframe src="#{crosspost.url}/embed" 
                class="mastodon-embed" 
                style="max-width: 100%; border: 0" 
                width="400" 
                allowfullscreen="allowfullscreen">
        </iframe>
        <script src="#{crosspost.account.credentials["base_url"]}/embed.js" async="async"></script>
      HTML
    end

    private

    def request_status(method, crosspost)
      credentials = crosspost.account.credentials
      base_url = credentials.fetch("base_url").chomp("/")
      # Status IDs are local to the instance, which the user can change.
      return unless URI(crosspost.url).origin == URI(base_url).origin && crosspost.remote_id.match?(/\A\d+\z/)

      url = "#{base_url}/api/v1/statuses/#{crosspost.remote_id}"
      # A write-only token can make even a public read fail.
      response = HTTParty.get(url) if method == :get
      if method == :delete || [401, 403, 404].include?(response.code)
        headers = {"Authorization" => "Bearer #{credentials.fetch("access_token")}"}
        response = HTTParty.public_send(method, url, headers:, follow_redirects: false)
        # A 404 can hide a private post if the token now belongs to someone else.
        if response.code == 404 && response.parsed_response.is_a?(Hash) && response["error"].present?
          owner = HTTParty.get("#{base_url}/api/v1/accounts/verify_credentials", headers:, follow_redirects: false)
          return :missing if owner.success? && owner["url"].present? && crosspost.url == "#{owner["url"]}/#{crosspost.remote_id}"
        end
      end
      response if response.success? && response["id"] == crosspost.remote_id
    end
  end
end
