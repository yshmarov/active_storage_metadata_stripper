# frozen_string_literal: true

require "test_helper"

[ActiveStorage::Blobs::RedirectController, ActiveStorage::Representations::RedirectController,
 ActiveStorage::Representations::ProxyController].each do |controller|
  controller.include(ActiveStorageMetadataStripper::OversizedImageGuard)
end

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

  test "refuses a variant of a flagged blob before decoding it" do
    @blob.update!(metadata: @blob.metadata.merge("safe" => false))
    variation_key = @blob.variant(resize_to_limit: [10, 10]).variation.key

    downloads = []
    ActiveSupport::Notifications.subscribed(->(*, payload) { downloads << payload[:key] },
                                            /download.*\.active_storage/) do
      get rails_blob_representation_path(@blob.signed_id, variation_key, @blob.filename)

      assert_response :forbidden

      get rails_blob_representation_proxy_path(@blob.signed_id, variation_key, @blob.filename)

      assert_response :forbidden
    end

    assert_empty downloads
  end

  test "serves a variant of a blob that wasn't flagged" do
    variant = @blob.variant(resize_to_limit: [10, 10])
    @blob.service.upload(variant.key, StringIO.new("resized"))

    get rails_blob_representation_path(@blob.signed_id, variant.variation.key, @blob.filename)

    assert_response :redirect
  end
end
