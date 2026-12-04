# frozen_string_literal: true

module Triptych
  module Adapters
    # Seam to Blish / host Verse publishing.
    module Publishing
      module_function

      def available?
        defined?(::Blish)
      end

      def client(source: :triptych)
        return nil unless available?

        ::Blish::Client.new(source: source)
      rescue StandardError
        nil
      end
    end
  end
end
