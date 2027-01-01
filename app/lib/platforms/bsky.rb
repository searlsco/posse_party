module Platforms
  class Bsky < Base
    TAG = "bsky"
    LABEL = "Bluesky"

    PDS_URL = "https://bsky.social"

    REQUIRED_CREDENTIALS = %w[email password].freeze
    CREDENTIAL_LABELS = {
      "password" => "App Password"
    }.freeze

    POST_CONSTRAINTS = Constants::DEFAULT_POST_CONSTRAINTS.merge(
      character_limit: 300,
      counter: ->(content) {
        # Bsky counts grapheme clusters with no special rules for handles or URLs
        content.grapheme_clusters.count
      }
    ).freeze

    DEFAULT_CROSSPOST_OPTIONS = Platforms::DEFAULT_CROSSPOST_OPTIONS.merge(
      url_transformer: AbbreviatesUrl.new,
      truncation_marker: "...",
      append_url_label_supported: true,
      append_url_label: "🔗",
      attach_link: true
    ).freeze

    MEDIA_CONSTRAINTS = MediaConstraints.new(max_images: 4, max_videos: 1, mixable: false).freeze

    EMBED_SUPPORTED = true

    def initialize
      @opens_session = OpensSession.new
      @assembles_rich_text_facets = AssemblesRichTextFacets.new
      @syndicates_bsky_post = SyndicatesBskyPost.new
      @finishes_video_post = FinishesVideoPost.new
    end

    def setup_docs_available?
      true
    end

    def publish!(crosspost, crosspost_config, crosspost_content)
      rich_text_facets = @assembles_rich_text_facets.assemble(crosspost_content.string, crosspost_content.pattern_ranges)
      @syndicates_bsky_post.syndicate!(crosspost, crosspost_config, crosspost_content.string, rich_text_facets)
    end

    def finishable?
      true
    end

    def finish!(crosspost)
      @finishes_video_post.finish(crosspost)
    end

    def deletion_permissions(account)
      session = @opens_session.open(account)
      ["app password"] if session.did.present? && session.access_token.present?
    end

    def engagement(crosspost)
      response = HTTParty.get("https://public.api.bsky.app/xrpc/app.bsky.feed.getPosts", query: {uris: crosspost.remote_id})
      return unless response.success?
      # An empty public feed can also mean the index is behind the repository.
      if response["posts"] == []
        session = @opens_session.open(crosspost.account)
        return unless (record = post_record(session, crosspost))

        lookup = HTTParty.get("#{session.pds}/xrpc/com.atproto.repo.getRecord", query: record)
        return Engagement.new(missing?: lookup.code == 400 && lookup["error"] == "RecordNotFound")
      end

      post = response["posts"]&.first
      Engagement.new(post["likeCount"], post["repostCount"]) if post&.dig("uri") == crosspost.remote_id
    end

    def delete_post(crosspost)
      session = @opens_session.open(crosspost.account)
      return Outcome.failure("Post does not belong to this Bluesky account.") unless (record = post_record(session, crosspost))

      # bskyrb 0.5.3 passes the session instead of its PDS URL to delete_record_uri.
      response = HTTParty.post("#{session.pds}/xrpc/com.atproto.repo.deleteRecord",
        headers: {"Authorization" => "Bearer #{session.access_token}", "Content-Type" => "application/json"},
        body: record.to_json)
      deletion_outcome(response.success? && response.parsed_response.is_a?(Hash) && response["error"].blank?)
    end

    def embed_html(crosspost)
      return nil unless crosspost.status == "published" && crosspost.url.present?

      # Use Bluesky's oEmbed API to get the proper embed code
      oembed_url = "https://embed.bsky.app/oembed?url=#{CGI.escape(crosspost.url)}"
      begin
        response = HTTParty.get(oembed_url)
        if response.success? && response.parsed_response["html"]
          response.parsed_response["html"]
        else
          # Fallback to manual blockquote if oEmbed fails
          <<~HTML
            <blockquote>
              <p>Loading Bluesky post...</p>
              <a href="#{crosspost.url}">View on Bluesky</a>
            </blockquote>
            <script async src="https://embed.bsky.app/static/embed.js" charset="utf-8"></script>
          HTML
        end
      rescue => e
        Rails.logger.error "Failed to fetch Bluesky oEmbed: #{e.message}"
        # Fallback to simple link
        %(<p><a href="#{crosspost.url}" target="_blank" rel="noopener">View on Bluesky</a></p>)
      end
    end

    private

    def post_record(session, crosspost)
      rkey = crosspost.remote_id[%r{\Aat://#{Regexp.escape(session.did)}/app\.bsky\.feed\.post/([^/]+)\z}, 1]
      {repo: session.did, collection: "app.bsky.feed.post", rkey:} if rkey
    end
  end
end
