# active_storage_metadata_stripper

[![Gem version](https://img.shields.io/gem/v/active_storage_metadata_stripper)](https://rubygems.org/gems/active_storage_metadata_stripper)
[![Downloads](https://img.shields.io/gem/dt/active_storage_metadata_stripper)](https://rubygems.org/gems/active_storage_metadata_stripper)
[![CI](https://github.com/yshmarov/active_storage_metadata_stripper/actions/workflows/ci.yml/badge.svg?branch=main)](https://github.com/yshmarov/active_storage_metadata_stripper/actions/workflows/ci.yml)
[![License: MIT](https://img.shields.io/badge/license-MIT-blue)](MIT-LICENSE)

**Remove identifying metadata before Rails stores an upload.** Strip GPS
coordinates and camera tags from images, author information from PDFs, and
selected location and media tags from audio and video. The gem rewrites a copy,
checks for the metadata it knows how to verify, and updates the Active Storage
blob from the resulting bytes.

Use it when the people receiving a file should see its contents without the
hidden metadata that can identify the sender. Extracted from
[EthicsPortal](https://ethicsportal.eu)'s upload pipeline.

## Install

Requires Ruby 3.2+, Rails 7.2–8.x with Active Storage, and local processing
tools on the process that receives uploads. CI covers Rails 7.2, 8.0, and 8.1.

```bash
bundle add active_storage_metadata_stripper
brew install vips exiftool qpdf
```

On Linux, install libvips **8.15 or later** for image rewriting. On Ubuntu
releases with a compatible libvips, the packages are `libvips-tools`,
`libimage-exiftool-perl`, and `qpdf`. ExifTool is needed for audio, video, and
PDFs. PDFs also need qpdf to rewrite the document and remove old revisions.

Opt in after declaring the attachments:

```ruby
class Submission < ApplicationRecord
  has_many_attached :documents
  strips_file_metadata :documents
end
```

For multipart form uploads, stripping runs after application validation and
before the record saves. Rails recalculates the blob's checksum, size, and
content type from the rewritten bytes. If supported-file processing fails,
the record gets `:metadata_stripping_failed` on `errors[:base]`. Customize the
message under `errors.messages.metadata_stripping_failed`.

## Supported formats

| Format | Processing and verification |
| --- | --- |
| JPEG, PNG, GIF, WebP, AVIF | libvips rewrites the image, then checks the dimensions and absence of EXIF, IPTC, and XMP fields it recognizes. |
| PDF | ExifTool strips metadata, qpdf rewrites the document to remove earlier revisions, and the gem checks the revision count and selected metadata. |
| MP3, M4A, MP4, MOV | ExifTool strips metadata and checks selected tags, including ID3 and QuickTime location fields. |

The gem detects formats from the bytes with Marcel. Files outside the
supported formats pass through, so validate accepted types in your app.
Inspect `ActiveStorageMetadataStripper.supported_content_types` for the
MIME allowlist.

**Image preservation in 0.1.0:** image rewriting can change encoding, and
animated images are rewritten from the first frame. Use a frame-preserving
pipeline for uploads where the animation matters.

## Files from email, imports, and direct uploads

The model hook receives Rails multipart uploads. For an import or an email
attachment, pass a local working copy to the gem before attaching it:

```ruby
ActiveStorageMetadataStripper.strip!(tempfile.path, content_type)
```

The method rewrites the path in place on success. Handle
`ActiveStorageMetadataStripper::Error` before storing the file. Browser
direct uploads reach storage before the model hook runs. Use a server-side
upload path if metadata must be removed before the first write to storage.

The defaults are 30 seconds per ExifTool or qpdf command and 10,000 pixels
on either side of an image. Set `command_timeout` and `max_image_dimension`
through `ActiveStorageMetadataStripper.configure` to match your upload limits.

## Oversized images

Stripping refuses an image wider or taller than `max_image_dimension`. Images
that reach storage another way, such as an attachment the model doesn't strip
or a direct upload, can still be decoded later by a variant. To stop an
oversized image (a decompression bomb) there too, flag it during analysis and
refuse to serve it:

```ruby
# config/initializers/active_storage.rb
Rails.application.config.after_initialize do
  Rails.application.config.active_storage.analyzers.prepend(ActiveStorageMetadataStripper::ImageAnalyzer)
end

Rails.application.config.to_prepare do
  [ActiveStorage::Blobs::RedirectController, ActiveStorage::Blobs::ProxyController,
   ActiveStorage::Representations::RedirectController, ActiveStorage::Representations::ProxyController]
    .each { it.include(ActiveStorageMetadataStripper::OversizedImageGuard) }
end
```

The analyzer is Rails' libvips image analyzer, so it runs only with the
`:vips` variant processor. It adds `"safe" => false` to the metadata of an
oversized blob, and the guard answers `403 Forbidden` for that blob. With
active_storage_authorization, include the guard in
`ActiveStorageAuthorization.serving_controllers` instead of the list above.

## Security and integration

The scope is embedded metadata. Redact visible content separately and apply
your own rules for active document content, retention, and access. Pair with
[active_storage_clamav](https://rubygems.org/gems/active_storage_clamav)
for malware scanning and
[active_storage_authorization](https://rubygems.org/gems/active_storage_authorization)
for download authorization.

See [Security](SECURITY.md) for the processing boundary and private reporting,
and the [changelog](CHANGELOG.md) for release history.

## Development

The suite runs the actual processing tools. Install libvips, ExifTool, and
qpdf, then run:

```bash
bundle install
bundle exec rake test
bundle exec rubocop
```

## License

[MIT](MIT-LICENSE). Maintained by [Yaroslav Shmarov](https://github.com/yshmarov).
