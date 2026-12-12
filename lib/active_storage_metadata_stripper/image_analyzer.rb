# frozen_string_literal: true

module ActiveStorageMetadataStripper
  # Rails' libvips analyzer, plus a "safe" => false flag on images wider or
  # taller than max_image_dimension. Reading the header doesn't decode the
  # pixels; a variant would, so OversizedImageGuard refuses to serve the blob.
  #
  #   config.active_storage.analyzers.prepend(ActiveStorageMetadataStripper::ImageAnalyzer)
  class ImageAnalyzer < ActiveStorage::Analyzer::ImageAnalyzer::Vips
    def metadata
      super.tap do |metadata|
        next unless oversized?(metadata)

        logger.warn("[ActiveStorageMetadataStripper] Image too large: #{metadata[:width]}x#{metadata[:height]}")
        metadata[:safe] = false
      end
    end

    private

    def oversized?(metadata)
      limit = ActiveStorageMetadataStripper.max_image_dimension
      metadata[:width].to_i > limit || metadata[:height].to_i > limit
    end
  end
end
