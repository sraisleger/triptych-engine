module Triptych
  module Panel
    class DealSlot < Phlex::HTML
      ROLE_LABELS = {
        "deepen" => "Deepen",
        "shift" => "Shift",
        "change" => "Change",
        "wild" => "Wild"
      }.freeze

      ROLE_DESCRIPTIONS = {
        "deepen" => "Same song, stripped down",
        "shift" => "Same song, different take",
        "change" => "Different song, same vibe",
        "wild" => "Surprise — the risky one"
      }.freeze

      def initialize(candidate:, slot_index:, session:)
        @candidate = candidate
        @slot_index = slot_index
        @session = session
      end

      def view_template
        div(
          id: "slot-#{@slot_index}",
          class: "deal-slot role-#{@candidate.role}#{' empty' if @candidate.empty?}",
          "data-controller": "triptych--slot",
          "data-triptych--slot-seam-id-value": @candidate.seam&.id.to_s,
          "data-triptych--slot-session-id-value": @session.id.to_s,
          "data-triptych--slot-role-value": @candidate.role
        ) do
          render_role_header
          if @candidate.empty?
            render_empty_state
          else
            render_candidate_content
            render_audition_button
            render_commit_button
          end
        end
      end

      private

      def render_role_header
        div(class: "slot-role-header") do
          span(class: "slot-number") { @slot_index.to_s }
          span(class: "slot-role") { ROLE_LABELS[@candidate.role] }
        end
      end

      def render_empty_state
        div(class: "slot-empty") do
          span(class: "slot-empty-icon") { "—" }
          span(class: "slot-empty-text") { "no #{ROLE_LABELS[@candidate.role].downcase} available here" }
        end
      end

      def render_candidate_content
        div(class: "slot-content") do
          div(class: "slot-work") { @candidate.work&.title&.truncate(28) || "Unknown" }
          div(class: "slot-meta") do
            span(class: "slot-kind") { @candidate.section&.kind || "—" }
            span(class: "slot-dot") { "·" }
            span(class: "slot-bpm") { "#{@candidate.take&.bpm&.round(1) || '—'} BPM" }
          end
          div(class: "slot-score-row") do
            render_seam_badge
            if @candidate.novelty && @candidate.novelty < 0.5
              span(class: "slot-heard") { "heard" }
            end
          end
        end
      end

      def render_seam_badge
        return unless @candidate.seam
        grade = @candidate.grade || "ungraded"
        score = @candidate.effective_score
        div(class: "seam-badge grade-#{grade}") do
          span(class: "grade-dot") { "" }
          span(class: "grade-score") { score&.round(3).to_s }
        end
      end

      def render_audition_button
        return unless @candidate.seam
        button(
          class: "slot-audition",
          "data-action": "click->triptych--slot#audition",
          "data-triptych--slot-target": "auditionBtn",
          title: "Preview 4s bridge"
        ) { "▷" }
      end

      def render_commit_button
        return unless @candidate.seam
        button(
          class: "slot-commit",
          "data-action": "click->triptych--slot#commit",
          "data-triptych--slot-target": "commitBtn",
          title: "Commit this seam"
        ) { "⇄" }
      end
    end
  end
end
