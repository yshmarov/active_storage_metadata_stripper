# frozen_string_literal: true

require "fileutils"
require "marcel"
require "pathname"
require "tempfile"
require "vips"

module ActiveStorageMetadataStripper
  # Each strip works on a copy beside the original, verifies the copy, and only
  # then copies it over the original. A failure at any step raises Error and
  # leaves the original as it was.
  module Stripper
    IMAGE_EXTENSIONS = {
      "image/avif" => ".avif",
      "image/gif" => ".gif",
      "image/jpeg" => ".jpg",
      "image/png" => ".png",
      "image/webp" => ".webp"
    }.freeze
    # Named loaders, never Vips::Image.new_from_file: libvips would otherwise pick
    # whichever of its loaders claims the bytes, including the unfuzzed ones.
    IMAGE_LOADERS = {
      "image/avif" => :heifload,
      "image/gif" => :gifload,
      "image/jpeg" => :jpegload,
      "image/png" => :pngload,
      "image/webp" => :webpload
    }.freeze
    EXIFTOOL_EXTENSIONS = {
      "application/pdf" => ".pdf",
      "video/mp4" => ".mp4",
      "video/quicktime" => ".mov",
      "audio/mpeg" => ".mp3",
      "audio/mp4" => ".m4a",
      "audio/x-m4a" => ".m4a"
    }.freeze
    EXIFTOOL_PRIVACY_TAGS = %w[
      -EXIF:all
      -XMP:all
      -IPTC:all
      -ID3:all
      -PDF:Author
      -PDF:Creator
      -PDF:Producer
      -QuickTime:GPSCoordinates
      -QuickTime:Location*
      -Keys:GPSCoordinates
      -Keys:Location*
      -UserData:GPSCoordinates
      -UserData:Location*
    ].freeze
    IMAGE_PRIVACY_FIELDS = /\A(?:exif|iptc|xmp)(?:-|$)/i

    module_function

    # Dispatch on the bytes: a JPEG declared as application/octet-stream is still
    # stored as image/jpeg, so the declared type is only a fallback.
    def strip!(path, declared_type = nil)
      content_type = Marcel::MimeType.for(Pathname.new(path), declared_type:)

      if IMAGE_LOADERS.key?(content_type)
        strip_image!(path, content_type)
      elsif EXIFTOOL_EXTENSIONS.key?(content_type)
        strip_with_exiftool!(path, content_type)
      end
    end

    def strip_image!(path, content_type)
      image = load_image(path, content_type)
      validate_image_dimensions!(image)

      with_sanitized_tempfile(path, IMAGE_EXTENSIONS.fetch(content_type)) do |sanitized|
        image.write_to_file(sanitized.path, keep: :none)
        verify_image!(sanitized.path, content_type, width: image.width, height: image.height)
        FileUtils.cp(sanitized.path, path)
      end
    rescue Vips::Error => e
      raise Error, "Image metadata could not be stripped", cause: e
    end

    def load_image(path, content_type)
      Vips::Image.public_send(IMAGE_LOADERS.fetch(content_type), path, access: :sequential)
    end

    def validate_image_dimensions!(image)
      limit = ActiveStorageMetadataStripper.max_image_dimension
      return if image.width <= limit && image.height <= limit

      raise Error, "Image dimensions exceed the safe processing limit"
    end

    def verify_image!(path, content_type, width:, height:)
      image = load_image(path, content_type)
      raise Error, "Sanitized image dimensions changed" unless image.width == width && image.height == height
      raise Error, "Image metadata could not be verified as removed" if image.get_fields.grep(IMAGE_PRIVACY_FIELDS).any?
    end

    def strip_with_exiftool!(path, content_type)
      raise Error, "ExifTool is unavailable" unless CommandRunner.available?("exiftool")

      with_sanitized_tempfile(path, EXIFTOOL_EXTENSIONS.fetch(content_type)) do |sanitized|
        FileUtils.cp(path, sanitized.path)

        stripped = CommandRunner.call("exiftool", "-all=", "-overwrite_original", "-quiet", sanitized.path)
        raise Error, "ExifTool could not strip file metadata" unless stripped.status.success?

        drop_pdf_revisions!(sanitized.path) if content_type == "application/pdf"
        verify_exiftool_metadata!(sanitized.path)
        FileUtils.cp(sanitized.path, path)
      end
    end

    # ExifTool strips a PDF by appending a revision, so the original Info
    # dictionary stays recoverable until qpdf rewrites the file without it.
    # Every revision ends in its own startxref.
    def drop_pdf_revisions!(path)
      raise Error, "qpdf is unavailable" unless CommandRunner.available?("qpdf")

      with_sanitized_tempfile(path, ".pdf") do |rewritten|
        result = CommandRunner.call("qpdf", "--warning-exit-0", path, rewritten.path)
        raise Error, "qpdf could not rewrite the PDF" unless result.status.success?
        raise Error, "Earlier PDF revisions could not be verified as removed" unless revision_count(rewritten.path) == 1

        FileUtils.cp(rewritten.path, path)
      end
    end

    # Streamed, so a 100 MB PDF isn't read into memory to count one token.
    def revision_count(path, chunk_size: 1024 * 1024)
      token = "startxref"
      count = 0
      carry = "".b

      File.open(path, "rb") do |file|
        while (chunk = file.read(chunk_size))
          window = carry + chunk
          count += window.scan(token).size
          carry = window.byteslice(-(token.bytesize - 1)..) || window
        end
      end

      count
    end

    def verify_exiftool_metadata!(path)
      result = CommandRunner.call("exiftool", "-s3", "-a", *EXIFTOOL_PRIVACY_TAGS, path, capture_output: true)
      raise Error, "ExifTool could not verify stripped metadata" unless result.status.success?
      raise Error, "File metadata could not be verified as removed" unless result.output.strip.empty?
    end

    def with_sanitized_tempfile(path, extension)
      Tempfile.create(["metadata-sanitized", extension], File.dirname(path)) do |tempfile|
        tempfile.binmode
        tempfile.close
        yield tempfile
      end
    end
  end
end
