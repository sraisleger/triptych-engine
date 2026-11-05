module Backbeat
  module Dimensions
    # Tracks current section awareness within a Triptych session.
    # Subscribes to :musical scale ticks to update section state.
    class SectionDimension < Subtext::BaseDimension
      def initialize(profile, config = {})
        super
        @current_section = nil
        @section_kind = nil
        @sections_visited = []
        @section_count = 0
      end

      def current_state
        {
          section: @current_section,
          kind: @section_kind,
          count: @section_count,
          visited: @sections_visited,
          in_intro: @section_kind == "intro",
          in_chorus: @section_kind == "chorus",
          in_outro: @section_kind == "outro",
          in_bridge: @section_kind == "bridge"
        }
      end

      def subscribe_to_tick
        Subtext::TickBus.subscribe_scale(:musical) do |msg|
          data = msg.data
          next unless data[:boundary] == :section
          update_section(data[:section], data[:section_kind])
        end
      end

      private

      def update_section(position, kind)
        previous = { section: @current_section, kind: @section_kind }
        @current_section = position
        @section_kind = kind
        @section_count += 1
        @sections_visited << { position: position, kind: kind, at: Time.current }
        @sections_visited.shift if @sections_visited.size > 100
        emit_state_change!(previous: previous, current: current_state)
      end
    end
  end
end
