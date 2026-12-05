# frozen_string_literal: true

module Triptych
  module Radio
    # TuningStatic — resolves the radio static reference recording used by
    # the tombstone wireless tuning transition. The operator can point at a
    # file with TRIPTYCH_RADIO_STATIC_PATH; otherwise we prefer a host-public
    # copy and fall back to the vendored multiplex reference during development.
    module TuningStatic
      MULTIPLEX_REFERENCE = File.expand_path(
        "../../../vendor/multiplex/public/assets/aistudio/Y2Mate.is_-_Radio_Tuning_Noise_Static_Sound_Effect_no_copyright_a16a4e44.mp3",
        __dir__
      ).freeze

      module_function

      def path
        candidates.find { |candidate| candidate.present? && File.file?(candidate) }
      end

      def candidates
        [
          env_path,
          rails_public_path("audio/radio/static.mp3"),
          rails_public_path("audio/radio_static.mp3"),
          MULTIPLEX_REFERENCE
        ].compact
      end

      def env_path
        configured = ENV["TRIPTYCH_RADIO_STATIC_PATH"].to_s
        return nil if configured.empty?
        return configured if File.file?(configured)

        if File.directory?(configured)
          Dir[File.join(configured, "*.{mp3,wav,ogg,m4a}")].sort.first
        end
      end

      def rails_public_path(relative)
        return nil unless defined?(::Rails) && ::Rails.respond_to?(:root) && ::Rails.root

        ::Rails.root.join("public", relative).to_s
      end

      def engine_root
        File.expand_path("../../..", __dir__)
      end
    end
  end
end
