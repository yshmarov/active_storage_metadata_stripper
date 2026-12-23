# Changelog

## [1.0.1](https://rubygems.org/gems/active_storage_metadata_stripper/versions/1.0.1)

- `OversizedImageGuard` now refuses a flagged image before Rails generates the
  variant. The response was a 403 before too, but the image had already been
  decoded.

## [1.0.0](https://rubygems.org/gems/active_storage_metadata_stripper/versions/1.0.0)

- First stable release, with the same API as 0.2.0. From now on, a breaking
  change comes only in a major version.

## [0.2.0](https://rubygems.org/gems/active_storage_metadata_stripper/versions/0.2.0)

- Add `ImageAnalyzer` and `OversizedImageGuard`. The analyzer flags images
  larger than `max_image_dimension` with `"safe" => false`, and the guard
  refuses to serve them, so no variant decodes them. Both are opt-in.
- Document native tool requirements, supported formats, direct-upload limits, and private vulnerability reporting.

## [0.1.0](https://rubygems.org/gems/active_storage_metadata_stripper/versions/0.1.0)

- First release, extracted from EthicsPortal: `strips_file_metadata` for
  models and `ActiveStorageMetadataStripper.strip!` for files that arrive
  another way, covering JPEG, PNG, GIF, WebP, AVIF, PDF, MP4, MOV, MP3 and M4A.
