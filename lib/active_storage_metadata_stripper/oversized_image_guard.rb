# frozen_string_literal: true

module ActiveStorageMetadataStripper
  # Answers 403 for a blob ImageAnalyzer flagged, before a variant processor
  # decodes it. Include it in every controller that serves blobs or their
  # representations, after the one that sets @blob.
  module OversizedImageGuard
    extend ActiveSupport::Concern

    included do
      before_action :refuse_oversized_image
      # Rails generates the variant in this callback; declaring it again moves
      # it behind the guard.
      before_action :set_representation if private_method_defined?(:set_representation)
    end

    private

    def refuse_oversized_image
      head :forbidden if @blob&.metadata&.fetch("safe", nil) == false
    end
  end
end
