require "test_helper"

class XTest < ActiveSupport::TestCase
  def test_uploads_an_image_with_alt_text
    item = CrosspostMedia.new(type: "image", url: "http://localhost:8765/photo-1.jpg", alt: "A photo")

    assert_equal "123", upload(item, "bsky_media_photos", "x_media_photo")
  end

  def test_failed_video_processing_allows_media_fallback
    item = CrosspostMedia.new(type: "video", url: "http://localhost:8765/clip.mp4")

    error = assert_raises(PublishesCrosspost::UnsupportedMediaError) do
      upload(item, "bsky_media_clip", "x_media_clip")
    end
    assert_instance_of X::MediaProcessingFailed, error.cause
    assert_equal item, error.media
  end

  def test_video_read_errors_allow_retry
    assert_retryable_read_error(IOError)
  end

  def test_video_file_system_errors_allow_retry
    assert_retryable_read_error(Errno::EIO)
  end

  def test_x_syndication
    user = New.create(User, email: "user@example.com")
    feed = fake_feed_from(user, "2025-01-28-justin.searls.co.atom.xml")
    user.accounts.find_or_create_by!(platform_tag: "x", label: "@testman", credentials: {
      api_key: "some_api_key",
      api_key_secret: "some_api_secret",
      access_token: "some_access_token",
      access_token_secret: "some_access_token_secret"
    })

    FetchesFeed.new.fetch!(feed, cache: false)

    crosspost = Post.find_by(remote_id: "https://justin.searls.co/takes/2024-10-26-13h47m04s/").crossposts.first
    crosspost.update!(status: "wip")

    perfect_vcr_match("x_take", except: [:headers]) do
      PublishesCrosspost.new.publish(crosspost.id)
    end

    assert_empty crosspost.reload.failures
    assert_equal "published", crosspost.status
    assert_equal 1, crosspost.attempts
    assert_equal "1886036391227732147", crosspost.remote_id
    assert_equal "https://x.com/searls/status/1886036391227732147", crosspost.url
    assert_equal "Look, all I want from political news—literally the only thing I’m asking for, and it isn’t much—is to tell me the literal future exactly as it will unfold so that my brain can go back to focusing on anything else.", crosspost.content

    # Post a Shot post
    crosspost = Post.find_by(remote_id: "https://justin.searls.co/shots/2024-10-28-09h56m20s/").crossposts.first
    crosspost.update!(status: "wip")

    perfect_vcr_match("x_shot", except: [:headers]) do
      PublishesCrosspost.new.publish(crosspost.id)
    end

    assert_empty crosspost.reload.failures
    assert_equal "published", crosspost.status
    assert_equal 1, crosspost.attempts
    assert_equal "1886039359113077138", crosspost.remote_id
    assert_equal "https://x.com/searls/status/1886039359113077138", crosspost.url
    assert_equal "Orlando, I love you 🎶 https://justin.searls.co/shots/2024-10-28-09h56m20s/", crosspost.content
  end

  private

  UnreadableVideo = Struct.new(:error, :closed) do
    def read
      raise error
    end

    def close!
      self.closed = true
    end
  end

  def assert_retryable_read_error(cause)
    item = CrosspostMedia.new(type: "video", url: "http://localhost:8765/clip.mp4")
    file = UnreadableVideo.new(cause)
    downloads = Mocktail.of_next(DownloadsMedia)
    stubs { downloads.download(item, max_bytes: Platforms::X::UploadsMedia::MAX_VIDEO_BYTES) }.with {
      DownloadsMedia::Download.new(file:)
    }

    Platforms::X.with_client(accounts(:admin_x_account)) do |client|
      error = assert_raises(X::InvalidMedia) { Platforms::X::UploadsMedia.new.upload(item, client) }
      assert_instance_of cause, error.cause
    end
    assert file.closed
  end

  def upload(item, download_cassette, upload_cassette)
    perfect_vcr_match(download_cassette, except: [:headers]) do
      # X generates a fresh multipart boundary for each upload.
      match_body = ->(request, recorded) { recorded.body == "[multipart]" || request.body == recorded.body }
      VCR.use_cassette(upload_cassette, record: :none, match_requests_on: [:method, :uri, match_body],
        allow_unused_http_interactions: false) do
        Platforms::X.with_client(accounts(:admin_x_account)) { |client| Platforms::X::UploadsMedia.new.upload(item, client) }
      end
    end
  end
end
