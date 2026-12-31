module Platforms
  class Linkedin < Base
    TAG = "linkedin"
    LABEL = "LinkedIn"
    API_BASE_URL = "https://api.linkedin.com/"

    REQUIRED_CREDENTIALS = %w[client_id access_token client_secret person_urn].freeze
    CREDENTIAL_LABELS = {
      "person_urn" => "Person URN"
    }.freeze

    POST_CONSTRAINTS = Constants::DEFAULT_POST_CONSTRAINTS.merge(
      character_limit: 3000
    ).freeze

    DEFAULT_CROSSPOST_OPTIONS = Platforms::DEFAULT_CROSSPOST_OPTIONS.merge(
      attach_link: true
    ).freeze

    MEDIA_CONSTRAINTS = MediaConstraints.new(max_images: 20, max_videos: 1, mixable: false).freeze

    RENEWABLE = true
    RENEWAL_URL_SUPPORTED = true
    IRRELEVANT_CONFIG_OPTIONS = [:append_url_label].freeze

    def initialize
      @calls_linkedin_api = CallsLinkedinApi.new
      @syndicates_linkedin_post = SyndicatesLinkedinPost.new
      @potentially_tells_user_to_renew_linkedin_access_token = PotentiallyTellsUserToRenewLinkedinAccessToken.new
      @finishes_linkedin_post = FinishesLinkedinPost.new
    end

    def setup_docs_available?
      true
    end

    def publish!(crosspost, crosspost_config, crosspost_content)
      @syndicates_linkedin_post.syndicate!(crosspost, crosspost_config, crosspost_content.string)
    end

    def finishable?
      true
    end

    def finish!(crosspost)
      @finishes_linkedin_post.finish(crosspost)
    end

    def deletion_permissions(account)
      response = HTTParty.post("https://www.linkedin.com/oauth/v2/introspectToken", timeout: 8,
        body: account.credentials.slice("client_id", "client_secret").merge(token: account.credentials.fetch("access_token")))
      return unless response.success?
      raise InvalidToken if response["active"] == false

      response["scope"]&.split(/[,\s]+/) if response["active"] == true
    end

    def delete_post(crosspost)
      result = @calls_linkedin_api.call(method: :delete, path: "rest/posts/#{CGI.escape(crosspost.remote_id)}",
        access_token: crosspost.account.credentials.fetch("access_token"))
      return Outcome.failure("LinkedIn rejected deletion (HTTP #{result.status}).") if !result.success? && result.status

      deletion_outcome(result.success?)
    end

    def renew!(account)
      @potentially_tells_user_to_renew_linkedin_access_token.potentially_tell(account)
    end

    def renewal_url(account, state)
      oauth_params = {
        response_type: "code",
        client_id: account.credentials["client_id"],
        redirect_uri: Rails.application.routes.url_helpers.credential_renewals_linkedin_url,
        scope: "openid profile w_member_social",
        state: state
      }

      "https://www.linkedin.com/oauth/v2/authorization?#{oauth_params.to_query}"
    end
  end
end
