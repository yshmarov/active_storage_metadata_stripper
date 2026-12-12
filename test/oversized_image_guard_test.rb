# frozen_string_literal: true

require "test_helper"

ActiveStorage::Blobs::RedirectController.include(ActiveStorageMetadataStripper::OversizedImageGuard)

class OversizedImageGuardTest < ActionDispatch::IntegrationTest
  setup do
    @blob = ActiveStorage::Blob.create_and_upload!(io: StringIO.new(tagged_jpeg), filename: "image.jpg")
  end

  test "serves a blob that wasn't flagged" do
    get rails_blob_path(@blob)

    assert_response :redirect
  end

  test "refuses a blob flagged unsafe" do
    @blob.update!(metadata: @blob.metadata.merge("safe" => false))

    get rails_blob_path(@blob)

    assert_response :forbidden
  end
end
