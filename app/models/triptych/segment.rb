require "fileutils"

module Triptych
  class Segment < ApplicationRecord
    belongs_to :take, foreign_key: :take_id, inverse_of: :segments, optional: true

    STATES = %w[rendering ready failed].freeze
    MAX_CACHE_BYTES = 2 * 1024 * 1024 * 1024  # 2GB ceiling

    validates :recipe_digest, presence: true, uniqueness: true
    validates :path, presence: true

    scope :ready,     -> { where(state: "ready") }
    scope :stale,     -> { where("last_used_at < ?", 7.days.ago) }
    scope :lru_order, -> { order(:last_used_at) }

    def ready?
      state == "ready"
    end

    class << self
      def total_cache_bytes
        ready.sum(:byte_size).to_i
      end

      def evict_stale
        stale.find_each { |s| s.evict! }
      end

      def enforce_ceiling!
        return if total_cache_bytes <= MAX_CACHE_BYTES

        excess = total_cache_bytes - MAX_CACHE_BYTES
        evicted = 0

        ready.lru_order.find_each do |seg|
          break if evicted >= excess
          seg.evict!
          evicted += seg.byte_size.to_i
        end
      end
    end

    def evict!
      FileUtils.rm_f(path) if path
      destroy
    end
  end
end
