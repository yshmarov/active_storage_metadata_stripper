# ActiveStorageMetadataStripper

Remove identifying metadata from Active Storage uploads before they are
stored: EXIF and GPS from photos, XMP and IPTC, ID3 tags, QuickTime location,
and PDF authors, including the copies earlier PDF revisions keep.

- **Verified, not hoped for.** Each file is rewritten on a copy, the copy is
  checked for leftover metadata, and only then does it replace the original.
- **Fails closed.** If a file can't be stripped and verified (a missing tool, a
  corrupt image, a timeout), the record isn't saved and the form shows an error.
  The upload is never stored with its metadata.
- **Trusts the bytes.** The format is detected from the file's content, so a
  photo uploaded as `application/octet-stream` is still stripped, and SVG
  bytes declared as `image/png` are never handed to libvips.
- **Bounded.** Images go through libvips with an explicit loader per format and
  a size limit checked before decoding. ExifTool and qpdf run without a shell,
  under a deadline that kills their process group.

| Format | Tool |
| --- | --- |
| JPEG, PNG, GIF, WebP, AVIF | libvips (ruby-vips) |
| PDF | ExifTool, then qpdf to drop earlier revisions |
| MP4, MOV, MP3, M4A | ExifTool |

Other types are stored as they are.

## Installation

Install the tools on every machine that accepts uploads:

```bash
apt-get install libvips-tools libimage-exiftool-perl qpdf
brew install vips exiftool qpdf
```

```ruby
gem "active_storage_metadata_stripper"
```

Without ExifTool or qpdf, images are still stripped, but PDF, audio and video
uploads are refused. Limit your accepted content types if you don't want to
install them.

## Usage

```ruby
class Report < ApplicationRecord
  has_many_attached :files
  has_one_attached :cover

  strips_file_metadata :files, :cover
end
```

Files uploaded through a form (`ActionDispatch::Http::UploadedFile`) are
stripped after validation and before the record saves, so an upload your
validators reject for its size, count or type is never processed. The blob's
checksum, size and content type are recomputed from the stripped bytes.

When a file can't be stripped, `errors[:base]` gets
`:metadata_stripping_failed` and the record isn't saved. Translate it under
`errors.messages.metadata_stripping_failed`.

For files that arrive another way (inbound email, an API, a background
import), strip them before attaching:

```ruby
ActiveStorageMetadataStripper.strip!(tempfile.path, content_type)
# raises ActiveStorageMetadataStripper::Error and leaves the file untouched on failure
```

## Configuration

```ruby
# config/initializers/active_storage_metadata_stripper.rb
ActiveStorageMetadataStripper.configure do |config|
  config.command_timeout = 30         # seconds for ExifTool and qpdf
  config.max_image_dimension = 10_000 # pixels, either side
end
```

## Works well with

- [active_storage_clamav](https://github.com/yshmarov/active_storage_clamav)
  scans the stored files for malware.
- [active_storage_authorization](https://github.com/yshmarov/active_storage_authorization)
  decides who may download them.

## Development

The tests run the real tools, so install libvips, ExifTool and qpdf first.

```bash
bundle install
bundle exec rake test
bundle exec rubocop
```

## License

MIT. Extracted from [EthicsPortal](https://ethicsportal.eu).
