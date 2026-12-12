# frozen_string_literal: true

require "active_support"
require "active_storage_metadata_stripper/version"

# Removes identifying metadata (EXIF, GPS, XMP, IPTC, ID3, PDF authors) from
# uploads before Active Storage stores them, and refuses the upload when that
# can't be verified. See README.md.
module ActiveStorageMetadataStripper
  class Error < StandardError; end

  autoload :Stripper, "active_storage_metadata_stripper/stripper"
  autoload :CommandRunner, "active_storage_metadata_stripper/command_runner"
  autoload :Model, "active_storage_metadata_stripper/model"
  autoload :ImageAnalyzer, "active_storage_metadata_stripper/image_analyzer"
  autoload :OversizedImageGuard, "active_storage_metadata_stripper/oversized_image_guard"

  # Seconds ExifTool and qpdf may run before their process group is killed.
  mattr_accessor :command_timeout, default: 30
  # Images wider or taller than this are refused before libvips decodes them,
  # and flagged unsafe by ImageAnalyzer.
  mattr_accessor :max_image_dimension, default: 10_000

  class << self
    def configure
      yield self
    end

    # Rewrites the file at path in place, or raises Error and leaves it untouched.
    # Types it doesn't know are left alone; see supported_content_types.
    def strip!(path, declared_type = nil)
      Stripper.strip!(path, declared_type)
    end

    def supported_content_types
      Stripper::IMAGE_LOADERS.keys + Stripper::EXIFTOOL_EXTENSIONS.keys
    end
  end
end

require "active_storage_metadata_stripper/engine" if defined?(Rails::Engine)
