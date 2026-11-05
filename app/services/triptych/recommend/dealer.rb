module Triptych
  module Recommend
    class Dealer
      ROLES = %w[deepen shift change wild].freeze

      Candidate = Struct.new(:role, :seam, :take, :work, :section, :score, :novelty, :empty, keyword_init: true) do
        def empty?
          empty
        end

        def effective_score
          seam&.effective_score
        end

        def grade
          seam&.grade
        end
      end

      attr_reader :session, :candidates

      def initialize(session:)
        @session = session
        @candidates = []
      end

      def call
        @candidates = [
          apply_slot_weight(deepen_slot, "deepen"),
          apply_slot_weight(shift_slot, "shift"),
          apply_slot_weight(change_slot, "change"),
          apply_slot_weight(wild_slot, "wild")
        ]
      end

      def apply_slot_weight(candidate, role)
        return candidate if candidate.empty?
        weight = slot_weight(role)
        if weight < 0.5
          # Phase suppresses this role — empty it
          empty(role)
        else
          candidate
        end
      end

      private

      def deepen_slot
        take = session.current_take
        return empty(:deepen) unless take

        # Same Take, different Arrangement — stripped or instrumental reading
        arrangements = take.arrangements.where.not(slug: "default")
        return empty(:deepen) if arrangements.empty?

        # Pick the most different arrangement (instrumental preferred)
        arr = arrangements.order(:created_at).first
        Candidate.new(
          role: "deepen",
          seam: nil,
          take: take,
          work: take.work,
          section: current_section,
          score: 1.0,
          novelty: 0.0,
          empty: false
        )
      end

      def shift_slot
        take = session.current_take
        return empty(:shift) unless take

        # Same Work, different Take — highest-scoring shift Seam from upcoming boundary
        section = upcoming_section(take)
        return empty(:shift) unless section

        seam = Triptych::Seam
          .where(from_section_id: section.id, relation: "shift")
          .usable_or_better
          .top_rated
          .first

        return empty(:shift) unless seam

        # Filter through spread axes
        return empty(:shift) unless passes_spread_filter?(seam)

        Candidate.new(
          role: "shift",
          seam: seam,
          take: seam.to_section.take,
          work: seam.to_section.take.work,
          section: seam.to_section,
          score: seam.effective_score,
          novelty: novelty_for(seam.to_section.take.work),
          empty: false
        )
      end

      def change_slot
        take = session.current_take
        return empty(:change) unless take

        section = upcoming_section(take)
        return empty(:change) unless section

        seam = Triptych::Seam
          .where(from_section_id: section.id, relation: "change")
          .usable_or_better
          .top_rated
          .first

        return empty(:change) unless seam
        return empty(:change) unless passes_spread_filter?(seam)

        Candidate.new(
          role: "change",
          seam: seam,
          take: seam.to_section.take,
          work: seam.to_section.take.work,
          section: seam.to_section,
          score: seam.effective_score,
          novelty: novelty_for(seam.to_section.take.work),
          empty: false
        )
      end

      def wild_slot
        take = session.current_take
        return empty(:wild) unless take

        section = upcoming_section(take)
        return empty(:wild) unless section

        # All seams from this section, any relation, scored by score × novelty
        seams = Triptych::Seam
          .where(from_section_id: section.id)
          .usable_or_better
          .to_a

        return empty(:wild) if seams.empty?

        # Score by surprise-adjusted: score × novelty
        scored = seams.map do |seam|
          next unless passes_spread_filter?(seam)
          nov = novelty_for(seam.to_section.take.work)
          [seam, seam.effective_score * nov, nov]
        end.compact

        return empty(:wild) if scored.empty?

        # Pick highest surprise-adjusted score
        best = scored.max_by { |_, adj, _| adj }
        seam = best[0]

        Candidate.new(
          role: "wild",
          seam: seam,
          take: seam.to_section.take,
          work: seam.to_section.take.work,
          section: seam.to_section,
          score: seam.effective_score,
          novelty: best[2],
          empty: false
        )
      end

      def empty(role)
        Candidate.new(role: role.to_s, seam: nil, take: nil, work: nil, section: nil, score: nil, novelty: nil, empty: true)
      end

      def current_section
        take = session.current_take
        return nil unless take
        pos = session.current_section_position || 0
        take.sections.ordered.where(position: pos).first || take.sections.ordered.first
      end

      def upcoming_section(take)
        pos = session.current_section_position || 0
        sections = take.sections.ordered.to_a
        # Find next section after current position
        current = sections.find { |s| s.position >= pos }
        current || sections.first
      end

      def works_heard_this_session
        return [] unless session.cuts.any?
        cut = session.cuts.first
        cut.cut_events.includes(:take).map { |e| e.take&.work_id }.compact.uniq
      end

      def novelty_for(work)
        heard = works_heard_this_session
        return 1.0 if heard.empty?
        heard.include?(work&.id) ? 0.3 : 1.0
      end

      def passes_spread_filter?(seam)
        # If no active spread, everything passes
        return true unless session.spread

        pool_query = session_phase.phase_query
        return true if pool_query.empty?

        to_section = seam.to_section
        to_take = to_section.take

        # Check allow_grades
        allow_grades = pool_query["allow_grades"] || pool_query[:allow_grades]
        if allow_grades && allow_grades.any?
          return false unless allow_grades.include?(seam.grade)
        end

        # Check energy constraints
        energy = pool_query["energy"] || pool_query[:energy] || {}
        if energy["min"] || energy[:min]
          min_val = energy["min"] || energy[:min]
          return false if to_section.energy && to_section.energy < min_val
        end
        if energy["max"] || energy[:max]
          max_val = energy["max"] || energy[:max]
          return false if to_section.energy && to_section.energy > max_val
        end

        # Check require_vocal
        require_vocal = pool_query["require_vocal"] || pool_query[:require_vocal]
        if require_vocal
          return false unless to_section.vocal_present
        end

        # Check section_kinds
        section_kinds = pool_query["section_kinds"] || pool_query[:section_kinds]
        if section_kinds && section_kinds.any?
          return false unless section_kinds.include?(to_section.kind)
        end

        # Check works constraint
        works = pool_query["works"] || pool_query[:works]
        if works && works.any?
          work_title = to_take.work&.title || ""
          matches = works.any? { |w| work_title.downcase.include?(w.to_s.downcase) }
          return false unless matches
        end

        true
      end

      def session_phase
        @session_phase ||= Triptych::Phases::SessionPhase.new(session: session)
      end

      def slot_weight(role)
        weights = session_phase.slot_weights
        weights[role.to_sym] || 1.0
      end

      class << self
        def deal(session)
          new(session:).call
        end
      end
    end
  end
end
