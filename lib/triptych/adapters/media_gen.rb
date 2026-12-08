# frozen_string_literal: true

require "json"
require "net/http"
require "uri"

module Triptych
  module Adapters
    # Dual-transport seam to Darkroom's generative media tools, pipelines,
    # and batches (TAP-040):
    #   - `:in_process` (default inside VAMP, calls `Darkroom::PublicApi`)
    #   - `:http` (calls `DARKROOM_API_URL` / `/darkroom/api/v1/*` post-extraction)
    #   - injectable `backend` for deterministic unit tests
    module MediaGen
      class << self
        attr_writer :backend, :http_base_url

        def available?
          !backend.nil? || defined?(::Darkroom::PublicApi) || http_base_url.present?
        end

        def backend
          @backend
        end

        def http_base_url
          @http_base_url || ENV["DARKROOM_API_URL"].presence
        end

        def list_tools
          return backend.list_tools if backend.respond_to?(:list_tools)
          return ::Darkroom::PublicApi.list_tools if defined?(::Darkroom::PublicApi)
          return http_get("/api/v1/tools")["tools"] || [] if http_base_url

          []
        rescue StandardError
          []
        end

        def execute_tool(tool_slug:, input:, model_slug: nil, caller_ref: {})
          if backend.respond_to?(:execute_tool)
            return backend.execute_tool(tool_slug: tool_slug, input: input, model_slug: model_slug, caller_ref: caller_ref)
          end
          if defined?(::Darkroom::PublicApi)
            return ::Darkroom::PublicApi.execute_tool(tool_slug: tool_slug, input: input, model_slug: model_slug, caller_ref: caller_ref)
          end
          if http_base_url
            return http_post("/api/v1/tools/#{tool_slug}/execute", { input: input, model_slug: model_slug, caller_ref: caller_ref })
          end

          raise Triptych::Error, "Darkroom is not available (neither Darkroom::PublicApi nor DARKROOM_API_URL configured)"
        end

        def run_pipeline(pipeline_ref:, initial_params: {}, caller_ref: {})
          if backend.respond_to?(:run_pipeline)
            return backend.run_pipeline(pipeline_ref: pipeline_ref, initial_params: initial_params, caller_ref: caller_ref)
          end
          if defined?(::Darkroom::PublicApi)
            return ::Darkroom::PublicApi.run_pipeline(pipeline_ref: pipeline_ref, initial_params: initial_params, caller_ref: caller_ref)
          end
          if http_base_url
            return http_post("/api/v1/pipelines/#{pipeline_ref}/execute", { initial_params: initial_params, caller_ref: caller_ref })
          end

          raise Triptych::Error, "Darkroom is not available"
        end

        def create_batch(name:, tool_slug:, items:, model_slug: nil, caller_ref: {})
          if backend.respond_to?(:create_and_run_batch)
            return backend.create_and_run_batch(name: name, tool_slug: tool_slug, items: items, model_slug: model_slug, caller_ref: caller_ref)
          end
          if defined?(::Darkroom::PublicApi)
            return ::Darkroom::PublicApi.create_and_run_batch(name: name, tool_slug: tool_slug, items: items, model_slug: model_slug, caller_ref: caller_ref)
          end
          if http_base_url
            return http_post("/api/v1/batches", { name: name, tool_slug: tool_slug, items: items, model_slug: model_slug, caller_ref: caller_ref })
          end

          raise Triptych::Error, "Darkroom is not available"
        end

def prediction_status(prediction_id)
  return backend.prediction_status(prediction_id) if backend.respond_to?(:prediction_status)
  return ::Darkroom::PublicApi.prediction_status(prediction_id) if defined?(::Darkroom::PublicApi)
  return http_get("/api/v1/predictions/#{prediction_id}") if http_base_url

  raise Triptych::Error, "Darkroom is not available"
end

        private

        def http_get(path)
          uri = URI.join(http_base_url, path)
          res = Net::HTTP.get_response(uri)
          JSON.parse(res.body)
        end

        def http_post(path, payload)
          uri = URI.join(http_base_url, path)
          req = Net::HTTP::Post.new(uri, { "Content-Type" => "application/json", "Accept" => "application/json" })
          req.body = JSON.generate(payload)
          res = Net::HTTP.start(uri.hostname, uri.port, use_ssl: uri.scheme == "https") { |http| http.request(req) }
          JSON.parse(res.body)
        end
      end
    end
  end
end
