# frozen_string_literal: true

module CacheHelper
  extend ActiveSupport::Concern

  included do
    setup do
      @previous_cache = Rails.cache
      Rails.cache = ActiveSupport::Cache::MemoryStore.new
    end

    teardown do
      Rails.cache = @previous_cache
    end
  end
end
