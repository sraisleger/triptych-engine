# frozen_string_literal: true

module Triptych
  module Adapters
    # Seam to Scythe (REAPER file bridge + tool registry) and Vybz (DAW adapter,
    # Techniques, AudioAnalysis, ReaperActions).
    module Daw
      module_function

      def scythe_available?
        return true if defined?(::Scythe)

        require "scythe"
        true
      rescue LoadError
        false
      end

      def vybz_available?
        return true if defined?(::Vybz)

        require "vybz"
        true
      rescue LoadError
        false
      end

      def bridge(instance: :default)
        raise Triptych::Error, "Scythe is not available" unless scythe_available?

        ::Scythe.bridge(instance: instance)
      end

      def daw_session(session = nil, transport: :bridge, **opts)
        raise Triptych::Error, "Vybz is not available" unless vybz_available?

        ::Vybz::DAW.for(:reaper, session, transport: transport, **opts)
      end

      def tool_schemas(profile: :dsl_production)
        return [] unless scythe_available?

        ::Scythe::Tools::Registry.for_profile(profile).map(&:to_openai_tool)
      end

      def call_tool(name, arguments = {}, instance: :default, session_key: :default, tier: :standard)
        raise Triptych::Error, "Scythe is not available" unless scythe_available?

        ctx = ::Scythe::DSL::SessionContext.for(session_key)
        ::Scythe::Tools::Registry.call(
          name,
          arguments,
          bridge: bridge(instance: instance),
          context: ctx,
          tier: tier
        )
      end
    end
  end
end
