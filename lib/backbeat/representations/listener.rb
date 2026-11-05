module Backbeat
  module Representations
    # Listener representation — an agent as an active listener with preferences.
    # Tracks listening state and provides feedback signals.
    class Listener < Subtext::Representations::Base
      def after_initialize
        @listening_since = nil
        @sections_heard = 0
        @splices_experienced = 0
        @last_feedback = nil
      end

      def start_listening!
        @listening_since = Time.current
      end

      def record_section!
        @sections_heard += 1
      end

      def record_splice!
        @splices_experienced += 1
      end

      def record_feedback(kind, intensity = :medium)
        @last_feedback = { kind: kind, intensity: intensity, at: Time.current }
      end

      def listening_duration
        return 0 unless @listening_since
        Time.current - @listening_since
      end

      def engagement_level
        return :unknown unless @sections_heard > 0
        case @sections_heard
        when 0..2 then :warming_up
        when 2..6 then :engaged
        when 6..12 then :immersed
        else :deep_listening
        end
      end

      def splice_receptivity
        return :neutral unless @splices_experienced > 0
        case @splices_experienced
        when 0..1 then :open
        when 2..4 then :receptive
        else :saturated
        end
      end

      def should_introduce_splice?
        engagement = engagement_level
        receptivity = splice_receptivity
        engagement == :immersed && receptivity != :saturated
      end

      def state
        {
          listening_since: @listening_since,
          duration: listening_duration,
          sections_heard: @sections_heard,
          splices_experienced: @splices_experienced,
          engagement: engagement_level,
          splice_receptivity: splice_receptivity,
          last_feedback: @last_feedback
        }
      end

      def inspect
        "<Backbeat::Listener engagement=#{engagement_level} receptivity=#{splice_receptivity}>"
      end
    end
  end
end
