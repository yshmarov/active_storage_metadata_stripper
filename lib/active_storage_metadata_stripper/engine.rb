# frozen_string_literal: true

module ActiveStorageMetadataStripper
  class Engine < Rails::Engine
    initializer "active_storage_metadata_stripper.model" do
      ActiveSupport.on_load(:active_record) { extend ActiveStorageMetadataStripper::Model }
    end
  end
end
