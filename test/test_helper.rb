# frozen_string_literal: true

ENV["RAILS_ENV"] = "test"
ENV["DATABASE_URL"] = "sqlite3::memory:"

require "tmpdir"
require "rails"
require "active_record/railtie"
require "action_controller/railtie"
require "active_job/railtie"
require "active_storage/engine"
require "active_storage_metadata_stripper"

class Dummy < Rails::Application
  config.root = __dir__
  config.eager_load = false
  config.logger = Logger.new(nil)
  config.secret_key_base = "test"
  config.hosts.clear
  config.active_job.queue_adapter = :test
  config.active_storage.service = :test
  config.active_storage.service_configurations = { test: { service: "Disk", root: Dir.mktmpdir } }
end
Rails.application.initialize!
require "rails/test_help"
require "minitest/mock"

ActiveRecord::Schema.verbose = false
ActiveRecord::Schema.define do
  create_table(:reports)

  create_table :active_storage_blobs do |t|
    t.string :key, null: false
    t.string :filename, null: false
    t.string :content_type
    t.text :metadata
    t.string :service_name, null: false
    t.bigint :byte_size, null: false
    t.string :checksum
    t.datetime :created_at, null: false
    t.index :key, unique: true
  end

  create_table :active_storage_attachments do |t|
    t.string :name, null: false
    t.references :record, null: false, polymorphic: true, index: false
    t.references :blob, null: false
    t.datetime :created_at, null: false
  end

  create_table :active_storage_variant_records do |t|
    t.belongs_to :blob, null: false, index: false
    t.string :variation_digest, null: false
  end
end

class Report < ActiveRecord::Base
  has_many_attached :files
  has_one_attached :cover
  has_one_attached :logo
  strips_file_metadata :files, :cover

  validate { errors.add(:files, :too_many) if files.size > 3 }
end

class ActiveSupport::TestCase # rubocop:disable Style/ClassAndModuleChildren
  PRIVACY_FIELDS = ActiveStorageMetadataStripper::Stripper::IMAGE_PRIVACY_FIELDS

  private

  # A JPEG carrying an EXIF Artist tag, as a camera or editor would leave it.
  def tagged_jpeg
    image = Vips::Image.black(20, 20).copy
    image.set_type(GObject::GSTR_TYPE, "exif-ifd0-Artist", "Jane Reporter")
    image.jpegsave_buffer
  end

  def tempfile(content, extension = "")
    Tempfile.create(["upload", extension]).tap do |file|
      file.binmode
      file.write(content)
      file.flush
    end
  end

  def upload(content = tagged_jpeg, type: "image/jpeg", filename: "evidence.jpg")
    file = Tempfile.new(["upload", File.extname(filename)])
    file.binmode
    file.write(content)
    file.rewind
    ActionDispatch::Http::UploadedFile.new(tempfile: file, filename:, type:)
  end

  def privacy_fields(bytes)
    Vips::Image.new_from_buffer(bytes, "").get_fields.grep(PRIVACY_FIELDS)
  end

  def exiftool(*args, path)
    IO.popen(["exiftool", *args, path], err: File::NULL, &:read)
  end
end
