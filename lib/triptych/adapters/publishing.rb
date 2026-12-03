# frozen_string_literal: true

module Triptych
  module Adapters
    # Seam to Blish / host Verse publishing.
    module Publishing
      module_function

      def available?
        defined?(::Blish)
      end

      def client
        return nil unless available?

        ::Blish::Client.new
      rescue StandardError
        nil
      end
    end
  end
end
