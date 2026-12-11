# frozen_string_literal: true

module ActiveStorageMetadataStripper
  # Extended into every Active Record model:
  #
  #   class Report < ApplicationRecord
  #     has_many_attached :files
  #     strips_file_metadata :files
  #   end
  #
  # Strips each file uploaded through a form, after validation and before the
  # record saves. A file that can't be stripped adds an error to :base, so the
  # record isn't saved with it.
  module Model
    def strips_file_metadata(*names)
      unless respond_to?(:metadata_stripped_attachments)
        class_attribute :metadata_stripped_attachments, instance_writer: false, default: []
        # Stripping runs ExifTool and libvips, so an upload the validators are
        # about to reject for its count, size or type never reaches them.
        after_validation :strip_file_metadata, if: -> { errors.empty? }
        include InstanceMethods
      end

      self.metadata_stripped_attachments = (metadata_stripped_attachments + names.map(&:to_s)).uniq.freeze
    end

    module InstanceMethods
      private

      def strip_file_metadata
        attachment_changes.slice(*metadata_stripped_attachments).each do |name, change|
          uploads(change).each do |upload, blob|
            ActiveStorageMetadataStripper.strip!(upload.tempfile.path, upload.content_type)
            # The blob was built from the original bytes: recompute its
            # checksum, size and content type from the stripped ones.
            blob.unfurl(upload.open)
          rescue ActiveStorageMetadataStripper::Error => e
            Rails.logger.warn("[ActiveStorageMetadataStripper] Stripping failed for #{name}: #{e.message}")
            errors.add(:base, :metadata_stripping_failed)
          end
        end
      end

      def uploads(change)
        pairs = case change
                when ActiveStorage::Attached::Changes::CreateMany then change.attachables.zip(change.blobs)
                when ActiveStorage::Attached::Changes::CreateOne then [[change.attachable, change.blob]]
                else []
                end
        pairs.select { |attachable, _blob| attachable.is_a?(ActionDispatch::Http::UploadedFile) }
      end
    end
  end
end
