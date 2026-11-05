module Triptych
  module Analysis
    class SeamMatrixBuilder
      # Pre-filter: only pair sections from takes with same work (shift)
      # or same style_cohort (change), and matching kinds

      attr_reader :results

      def initialize(limit: nil, relation: nil)
        @limit = limit
        @relation = relation
        @results = { built: 0, skipped: 0, errors: [] }
      end

      def call
        candidate_pairs.each do |from_section, to_section, relation|
          build_seam(from_section, to_section, relation)
        end
        @results
      end

      private

      def candidate_pairs
        pairs = []

        # Shift: same work, different takes, matching kinds
        shift_pairs.each { |pair| pairs << [*pair, "shift"] }

        # Change: same style_cohort, different works, matching kinds
        change_pairs.each { |pair| pairs << [*pair, "change"] }

        # Self: sequential sections within same take (for normal playback)
        self_pairs.each { |pair| pairs << [*pair, "self"] }

        pairs = pairs.first(@limit) if @limit
        pairs = pairs.select { |_, _, rel| rel == @relation } if @relation
        pairs
      end

      def shift_pairs
        pairs = []
        Triptych::Work.joins(:takes).where(triptych_takes: { segment_status: "ready" })
          .where("triptych_takes.bpm_source = 'librosa'")
          .find_each do |work|
          takes = work.takes.where(segment_status: "ready", bpm_source: "librosa").to_a
          next unless takes.size > 1

          takes.combination(2).each do |take_a, take_b|
            match_sections_by_kind(take_a, take_b).each do |sa, sb|
              pairs << [sa, sb]
            end
          end
        end
        pairs
      end

      def change_pairs
        pairs = []
        Triptych::StyleCohort.joins(takes: :sections)
          .where(triptych_takes: { segment_status: "ready", bpm_source: "librosa" })
          .distinct.find_each do |cohort|
          takes = cohort.takes.where(segment_status: "ready", bpm_source: "librosa").to_a
          next unless takes.size > 1

          # Group by work to avoid pairing takes from same work (that's shift)
          by_work = takes.group_by(&:work_id)
          works = by_work.keys
          works.combination(2).each do |w1, w2|
            by_work[w1].each do |ta|
              by_work[w2].each do |tb|
                match_sections_by_kind(ta, tb).each do |sa, sb|
                  pairs << [sa, sb]
                end
              end
            end
          end
        end
        pairs
      end

      def self_pairs
        pairs = []
        Triptych::Take.where(segment_status: "ready", bpm_source: "librosa").find_each do |take|
          sections = take.sections.ordered.to_a
          sections.each_cons(2) do |sa, sb|
            pairs << [sa, sb]
          end
        end
        pairs
      end

      def match_sections_by_kind(take_a, take_b)
        pairs = []
        sections_a = take_a.sections.ordered.to_a
        sections_b = take_b.sections.ordered.to_a

        sections_a.each do |sa|
          sections_b.each do |sb|
            next if sa.kind != sb.kind
            # Confidence gate: skip low-confidence sections
            next if sa.confidence && sa.confidence < 0.4
            next if sb.confidence && sb.confidence < 0.4
            pairs << [sa, sb]
          end
        end
        pairs
      end

      def build_seam(from_section, to_section, relation)
        # Check for existing seam
        existing = Triptych::Seam.find_by(
          from_section_id: from_section.id,
          to_section_id: to_section.id,
          relation: relation
        )

        if existing && existing.scorer_version == scorer_version
          @results[:skipped] += 1
          return
        end

        # Run aligner
        alignment = Triptych::Analysis::TransientAligner.align(
          from_section: from_section,
          to_section: to_section
        )

        if alignment[:error]
          @results[:errors] << { from: from_section.id, to: to_section.id, error: alignment[:error] }
          return
        end

        # Run scorer
        scored = Triptych::Analysis::SeamScorer.score(
          from_section: from_section,
          to_section: to_section,
          alignment: alignment
        )

        # Upsert seam
        seam = existing || Triptych::Seam.new(
          from_section_id: from_section.id,
          to_section_id: to_section.id,
          relation: relation
        )

        seam.update!(
          offset_ms: alignment[:offset_ms],
          correlation: alignment[:correlation],
          tempo_ratio: scored[:tempo_ratio],
          energy_delta: scored[:energy_delta],
          quantize: scored[:quantize],
          crossfade_ms: scored[:crossfade_ms],
          center_crossfade: true,
          bridge_strategy: scored[:bridge_strategy],
          score: scored[:score],
          grade: scored[:grade],
          scorer_version: scorer_version
        )

        @results[:built] += 1
      rescue => e
        @results[:errors] << { from: from_section.id, to: to_section.id, error: e.message }
      end

      def scorer_version
        "v1.0"
      end

      class << self
        def build(limit: nil, relation: nil)
          new(limit:, relation:).call
        end
      end
    end
  end
end
