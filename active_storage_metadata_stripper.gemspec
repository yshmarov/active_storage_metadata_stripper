# frozen_string_literal: true

require_relative "lib/active_storage_metadata_stripper/version"

Gem::Specification.new do |spec|
  spec.name = "active_storage_metadata_stripper"
  spec.version = ActiveStorageMetadataStripper::VERSION
  spec.authors = ["Yaroslav Shmarov"]
  spec.email = ["yashm@outlook.com"]

  spec.summary = "Strip EXIF, GPS, XMP, PDF author and other identifying metadata from Active Storage uploads."
  spec.description = <<~DESCRIPTION
    Removes identifying metadata from uploads before Active Storage stores
    them: EXIF and GPS from photos, XMP and IPTC, ID3 tags, QuickTime location,
    and PDF authors including earlier PDF revisions. Each file is rewritten on
    a copy, verified and only then swapped in; if stripping can't be verified
    the upload is refused rather than stored with its metadata. Images go
    through libvips with explicit loaders, PDFs, audio and video through
    ExifTool and qpdf. In production at EthicsPortal.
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

  spec.files = Dir["config/**/*", "lib/**/*", "CHANGELOG.md", "MIT-LICENSE", "README.md"]
  spec.require_paths = ["lib"]

  spec.add_dependency "activestorage", ">= 7.2", "< 9"
  spec.add_dependency "marcel", ">= 1.0"
  spec.add_dependency "railties", ">= 7.2", "< 9"
  spec.add_dependency "ruby-vips", ">= 2.1"
end
