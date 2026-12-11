# frozen_string_literal: true

require "test_helper"

class StripperTest < ActiveSupport::TestCase
  test "removes EXIF from a JPEG and keeps the picture" do
    file = tempfile(tagged_jpeg, ".jpg")

    assert_not_empty privacy_fields(File.binread(file.path))

    ActiveStorageMetadataStripper.strip!(file.path, "image/jpeg")

    assert_empty privacy_fields(File.binread(file.path))
    assert_equal 20, Vips::Image.new_from_file(file.path).width
  end

  test "trusts the bytes over the declared type" do
    file = tempfile(tagged_jpeg)

    ActiveStorageMetadataStripper.strip!(file.path, "application/octet-stream")

    assert_empty privacy_fields(File.binread(file.path))
  end

  test "never hands SVG bytes declared as an image to libvips" do
    svg = %(<svg xmlns="http://www.w3.org/2000/svg" width="4" height="4"></svg>)
    file = tempfile(svg, ".png")
    refuse = ->(*) { flunk "libvips was handed SVG" }

    Vips::Image.stub(:pngload, refuse) do
      Vips::Image.stub(:new_from_file, refuse) { ActiveStorageMetadataStripper.strip!(file.path, "image/png") }
    end

    assert_equal svg, File.read(file.path)
  end

  test "refuses a corrupt image" do
    file = tempfile("not a real image", ".jpg")

    assert_raises(ActiveStorageMetadataStripper::Error) do
      ActiveStorageMetadataStripper.strip!(file.path, "image/jpeg")
    end
  end

  test "refuses an image over the size limit before rewriting it" do
    file = tempfile(Vips::Image.black(30, 10).jpegsave_buffer, ".jpg")
    original = File.binread(file.path)
    ActiveStorageMetadataStripper.max_image_dimension = 20

    error = assert_raises(ActiveStorageMetadataStripper::Error) do
      ActiveStorageMetadataStripper.strip!(file.path, "image/jpeg")
    end

    assert_equal "Image dimensions exceed the safe processing limit", error.message
    assert_equal original, File.binread(file.path)
  ensure
    ActiveStorageMetadataStripper.max_image_dimension = 10_000
  end

  test "leaves types it doesn't know alone" do
    file = tempfile("hello", ".txt")

    ActiveStorageMetadataStripper.strip!(file.path, "text/plain")

    assert_equal "hello", File.read(file.path)
  end

  test "removes a PDF author for good, not just from the latest revision" do
    file = pdf_by("Jane Reporter")

    assert_equal "Jane Reporter", exiftool("-s3", "-PDF:Author", file.path).strip

    ActiveStorageMetadataStripper.strip!(file.path, "application/pdf")
    # Undoing ExifTool's own incremental update would restore the author if
    # the earlier revision were still in the file.
    system("exiftool", "-PDF-update:all=", "-overwrite_original", "-quiet", file.path, out: File::NULL, err: File::NULL)

    assert_empty exiftool("-s3", "-PDF:Author", file.path).strip
    assert_equal 1, ActiveStorageMetadataStripper::Stripper.revision_count(file.path)
  end

  test "keeps the original when ExifTool is missing" do
    file = pdf_by("Jane Reporter")
    original = File.binread(file.path)

    error = without_executable("exiftool") do
      assert_raises(ActiveStorageMetadataStripper::Error) { ActiveStorageMetadataStripper.strip!(file.path) }
    end

    assert_equal "ExifTool is unavailable", error.message
    assert_equal original, File.binread(file.path)
  end

  test "keeps the original PDF when qpdf is missing to drop its earlier revisions" do
    file = pdf_by("Jane Reporter")
    original = File.binread(file.path)

    error = without_executable("qpdf") do
      assert_raises(ActiveStorageMetadataStripper::Error) { ActiveStorageMetadataStripper.strip!(file.path) }
    end

    assert_equal "qpdf is unavailable", error.message
    assert_equal original, File.binread(file.path)
  end

  test "keeps the original when verification still finds metadata" do
    file = pdf_by("Jane Reporter")
    original = File.binread(file.path)
    leftover = ActiveStorageMetadataStripper::CommandRunner::Result.new(status: Process::Status.wait(spawn("true")),
                                                                        output: "Jane Reporter")
    runner = ActiveStorageMetadataStripper::CommandRunner.method(:call)
    fake = ->(*command, **options) { options[:capture_output] ? leftover : runner.call(*command, **options) }

    error = ActiveStorageMetadataStripper::CommandRunner.stub(:call, fake) do
      assert_raises(ActiveStorageMetadataStripper::Error) { ActiveStorageMetadataStripper.strip!(file.path) }
    end

    assert_equal "File metadata could not be verified as removed", error.message
    assert_equal original, File.binread(file.path)
  end

  test "counts PDF revisions whose marker straddles two reads" do
    file = tempfile("%PDF startxref 1 startxref 2")

    assert_equal 2, ActiveStorageMetadataStripper::Stripper.revision_count(file.path, chunk_size: 5)
  end

  test "covers the common evidence formats" do
    assert_empty %w[image/jpeg image/png application/pdf video/mp4 audio/mpeg] -
                 ActiveStorageMetadataStripper.supported_content_types
  end

  private

  # A single-revision PDF with an author in its Info dictionary.
  def pdf_by(author)
    dir = Dir.mktmpdir
    path = File.join(dir, "evidence.pdf")
    system("qpdf", "--empty", "#{path}.tmp", exception: true)
    system("exiftool", "-PDF:Author=#{author}", "-overwrite_original", "-quiet", "#{path}.tmp", exception: true)
    system("qpdf", "#{path}.tmp", path, exception: true)
    File.open(path)
  end

  def without_executable(name, &)
    original = ActiveStorageMetadataStripper::CommandRunner.method(:available?)
    ActiveStorageMetadataStripper::CommandRunner.stub(:available?, lambda { |exe|
      exe != name && original.call(exe)
    }, &)
  end
end
