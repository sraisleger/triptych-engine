# frozen_string_literal: true

module Triptych
  module Adapters
    # Seam to VAMP's RagnarQueryService / RagnarService vector corpora
    # (`:scythe_bridge`, `:tabs`, `:song_analyses`, `:reaper_scripts`).
    # Degrades cleanly to empty context when running standalone.
    module Rag
      class << self
        attr_accessor :custom_retriever

        def available?
          !custom_retriever.nil? || defined?(::RagnarQueryService)
        end

        def retrieve_context(query, db_name:, top_k: 5)
          if custom_retriever
            return custom_retriever.call(query, db_name: db_name, top_k: top_k).to_s
          end
          return "" unless defined?(::RagnarQueryService)

          ::RagnarQueryService.retrieve_context(query.to_s, db_name: db_name.to_sym, top_k: top_k).to_s
        rescue StandardError
          ""
        end
      end
    end
  end
end
