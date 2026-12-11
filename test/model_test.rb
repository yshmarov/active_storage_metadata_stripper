# frozen_string_literal: true

require "test_helper"

class ModelTest < ActiveSupport::TestCase
  test "stores the stripped bytes with a checksum that matches them" do
    report = Report.create!(files: [upload])
    stored = report.files.first

    assert_empty privacy_fields(stored.download)
    assert_equal Digest::MD5.base64digest(stored.download), stored.blob.checksum
  end

  test "stores an image uploaded as application/octet-stream as what it is" do
    report = Report.create!(files: [upload(type: "application/octet-stream", filename: "evidence")])

    assert_equal "image/jpeg", report.files.first.content_type
    assert_empty privacy_fields(report.files.first.download)
  end

  test "strips a has_one_attached too" do
    report = Report.create!(cover: upload)

    assert_empty privacy_fields(report.cover.download)
  end

  test "leaves attachments the model didn't name alone" do
    report = Report.create!(logo: upload)

    assert_not_empty privacy_fields(report.logo.download)
  end

  test "refuses to save a file it couldn't strip" do
    report = Report.new(files: [upload("not a real image")])

    assert_not report.save
    assert_includes report.errors[:base], I18n.t("errors.messages.metadata_stripping_failed")
    assert_equal 0, ActiveStorage::Attachment.count
  end

  test "leaves an upload the validators reject unprocessed" do
    report = Report.new(files: Array.new(4) { upload })

    ActiveStorageMetadataStripper.stub(:strip!, ->(*) { flunk "stripped a rejected upload" }) do
      assert_not report.save
    end
  end
end
