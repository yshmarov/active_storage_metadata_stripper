# frozen_string_literal: true

require_relative "lib/active_storage_metadata_stripper/version"

Gem::Specification.new do |spec|
  spec.name = "active_storage_metadata_stripper"
  spec.version = ActiveStorageMetadataStripper::VERSION
  spec.authors = ["Yaroslav Shmarov"]
  spec.email = ["yashm@outlook.com"]

  spec.summary = "Remove identifying metadata from Rails uploads before storage."
  spec.description = <<~DESCRIPTION
    Remove EXIF and GPS from photos, author information from PDFs, and selected
    ID3 and QuickTime tags from audio and video. Opt in per Active Storage
    attachment or process a local file before importing it. The gem rewrites
    supported files on a copy, verifies selected metadata is gone, and updates
    the blob's checksum and size. Uses libvips, ExifTool, and qpdf on the host.
    Extracted from EthicsPortal's upload pipeline.
  DESCRIPTION
  spec.homepage = "https://github.com/yshmarov/active_storage_metadata_stripper"
  spec.license = "MIT"
  spec.required_ruby_version = ">= 3.2"

  spec.metadata["homepage_uri"] = spec.homepage
  spec.metadata["source_code_uri"] = "#{spec.homepage}/tree/main"
  spec.metadata["changelog_uri"] = "#{spec.homepage}/blob/main/CHANGELOG.md"
  spec.metadata["documentation_uri"] = "#{spec.homepage}#readme"
  spec.metadata["bug_tracker_uri"] = "#{spec.homepage}/issues"
  spec.metadata["rubygems_mfa_required"] = "true"

  spec.files = Dir["config/**/*", "lib/**/*", "CHANGELOG.md", "MIT-LICENSE", "README.md", "SECURITY.md"]
  spec.require_paths = ["lib"]

  spec.add_dependency "activestorage", ">= 7.2", "< 9"
  spec.add_dependency "marcel", ">= 1.0"
  spec.add_dependency "railties", ">= 7.2", "< 9"
  spec.add_dependency "ruby-vips", ">= 2.1"
end
