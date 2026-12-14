# Photos on the web open in the photo viewer (photo_viewer_controller.js) when tapped:
# full screen, swipe or tap through the photos around them, pinch to zoom. A tap on a photo
# never goes anywhere else. Email photos are plain images.
module PhotosHelper
  DISPLAY_LONG_EDGE = 1600 # Answer's :display variant

  # The photo as the viewer shows it: an answer's :display copy, or a draft's own file
  # (drafts are shrunk in the browser before they upload).
  def full_photo(attachment)
    attachment.record.is_a?(Answer) ? Answer.display_image(attachment) : attachment
  end

  # [width, height] of the copy the viewer and the issue page show, from the blob's
  # metadata, so an <img> can save its space before the file loads. nil when not known.
  def photo_size(attachment)
    width, height = attachment.blob.metadata.values_at("width", "height").map(&:to_i)
    return unless width.positive? && height.positive?

    scale = [ DISPLAY_LONG_EDGE.to_f / [ width, height ].max, 1 ].min
    [ (width * scale).round, (height * scale).round ]
  end

  # A button around a photo that opens the viewer. caption is who shared it and text the
  # photo's own caption; link and link_text lead to its issue on pages away from the issue.
  # The block is the image.
  def photo_button(attachment, caption:, text: nil, link: nil, link_text: nil, **options, &block)
    width, height = photo_size(attachment)
    data = { action: "photo-viewer#open", photo_src: url_for(full_photo(attachment)), photo_caption: caption, photo_text: text.presence,
             photo_link: link, photo_link_text: link_text, photo_width: width, photo_height: height }.compact
    tag.button(type: "button", data: data.merge(options.delete(:data) || {}),
               aria: { label: "Open photo#{" from #{caption}" if caption}" }, **options, &block)
  end
end
