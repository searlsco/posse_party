CrosspostMedia = Struct.new(:type, :url, :poster_url, :alt) do
  def image?
    type == "image"
  end

  def video?
    type == "video"
  end
end
