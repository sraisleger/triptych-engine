module Triptych
  module Panel
    class Now < Phlex::HTML
      def initialize(session:, take:)
        @session = session
        @take = take
      end

      def view_template
        div(id: "triptych-now", class: "panel-now") do
          div(class: "panel-label") { "Now" }

          div(class: "now-title") { @take.work&.title || "Unknown" }
          div(class: "now-meta") do
            span(class: "now-kind") { @take.kind }
            span(class: "now-dot") { "·" }
            span { "#{@take.bpm&.round(1)} BPM" }
            span(class: "now-dot") { "·" }
            span { format_duration(@take.duration_seconds) }
          end

          # Current section
          section = current_section
          if section
            div(class: "now-section") do
              span(class: "now-section-kind") { section.kind }
              if section.energy
                span(class: "now-dot") { "·" }
                span(class: "now-energy") { "energy #{section.energy&.round(2)}" }
              end
              if section.vocal_present
                span(class: "now-dot") { "·" }
                span(class: "now-vocal") { "vox" }
              end
            end
          end

          # Phase indicator
          phase = current_phase
          if phase
            div(class: "now-phase phase-#{phase}") { phase.to_s.humanize }
          end
        end
      end

      private

      def current_section
        pos = @session.current_section_position || 0
        @take.sections.ordered.where(position: pos).first || @take.sections.ordered.first
      end

      def current_phase
        Triptych::Phases::SessionPhase.new(session: @session).current_phase
      end

      def format_duration(seconds)
        return "—" unless seconds
        m = (seconds / 60).to_i
        s = (seconds % 60).round
        "#{m}:#{s.to_s.rjust(2, '0')}"
      end
    end
  end
end
