class Platforms::X
  # https://docs.x.com/x-api/media/quickstart/media-upload-chunked
  class UploadsMedia
    MAX_IMAGE_BYTES = 5.megabytes
    MAX_VIDEO_BYTES = 512.megabytes

    def initialize
      @downloads_media = DownloadsMedia.new
      @prepares_image_upload = PreparesImageUpload.new
    end

    # Returns the media ID to attach to a post
    def upload(item, client)
      alt_text = item.alt.presence&.truncate(1000)
      media = if item.video?
        download = @downloads_media.download(item, max_bytes: MAX_VIDEO_BYTES)
        client.upload_media(download.file, media_category: "tweet_video", alt_text:)
      else
        download = @downloads_media.download(item)
        image = @prepares_image_upload.prepare(item, download.bytes, download.content_type, max_bytes: MAX_IMAGE_BYTES)
        client.upload_media(StringIO.new(image.bytes), alt_text:)
      end
      media.fetch("id")
    rescue ::X::InvalidMedia, ::X::MediaProcessingFailed => error
      # X wraps local read failures in InvalidMedia. Retry without rejecting the attachment.
      raise if error.cause in IOError | SystemCallError

      raise PublishesCrosspost::UnsupportedMediaError.new(item, "X failed to process #{item.type} #{item.url}")
    ensure
      download&.file&.close!
    end
  end
end
