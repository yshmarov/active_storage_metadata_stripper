# frozen_string_literal: true

require "test_helper"

class ImageAnalyzerTest < ActiveSupport::TestCase
  test "measures an image within the limit and leaves it unflagged" do
    metadata = analyze(Vips::Image.black(20, 10).pngsave_buffer)

    assert_equal({ width: 20, height: 10 }, metadata)
  end

  test "flags an image wider than the limit as unsafe" do
    with_max_image_dimension(15) do
      metadata = analyze(Vips::Image.black(20, 10).pngsave_buffer)

      assert_equal({ width: 20, height: 10, safe: false }, metadata)
    end
  end

  test "flags an image taller than the limit as unsafe" do
    with_max_image_dimension(15) do
      assert_equal({ width: 10, height: 20, safe: false }, analyze(Vips::Image.black(10, 20).pngsave_buffer))
    end
  end

  private

  def analyze(bytes)
    blob = ActiveStorage::Blob.create_and_upload!(io: StringIO.new(bytes), filename: "image.png")
    ActiveStorageMetadataStripper::ImageAnalyzer.new(blob).metadata
  end

  def with_max_image_dimension(limit)
    original = ActiveStorageMetadataStripper.max_image_dimension
    ActiveStorageMetadataStripper.max_image_dimension = limit
    yield
  ensure
    ActiveStorageMetadataStripper.max_image_dimension = original
  end
end
