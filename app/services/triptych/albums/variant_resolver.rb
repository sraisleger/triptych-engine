module Triptych
  module Albums
    # Variant resolution per spec §5.3: for track (work) + variant (cohort),
    # prefer a ready cover in the cohort (deterministic lowest id), then fall
    # back — base_take override → first ready take of the work → previous
    # variant's take — never blocking playback on cohort gaps. The report
    # surfaces matched/fallback/missing plus which pending cohort covers
    # would upgrade a fallback to matched if segmented.
    class VariantResolver
      Resolution = Data.define(:take, :status, :reason)

      class << self
        def report(album)
          variants = album.variants_ordered.to_a
          {
            album: { id: album.id, slug: album.slug, title: album.title, state: album.state },
            variants: variants.map { |v| { key: v.key, name: v.name, id: v.id, cohort_id: v.style_cohort_id } },
            tracks: album.tracks_ordered.includes(:work, :base_take).map { |track| track_report(track, variants) }
          }
        end

        def resolve(track:, variant:, previous_take_id: nil)
          take = track_query(track, cohort_id: variant.style_cohort_id).order(:id).first
          return Resolution.new(take, "matched", "cohort_cover") if take

          base = track.base_take
          return Resolution.new(base, "fallback", "base_override") if base&.segment_status == "ready"

          work_take = track_query(track).order(:id).first
          return Resolution.new(work_take, "fallback", "work_take") if work_take

          if previous_take_id
            prev = track_query(track).find_by(id: previous_take_id)
            return Resolution.new(prev, "fallback", "flat") if prev
          end

          Resolution.new(nil, "missing", "no_ready_takes")
        end

        private

        def track_query(track, cohort_id: nil)
          scope = Triptych::Take.where(work_id: track.work_id, segment_status: "ready")
          scope = scope.where(kind: "cover", style_cohort_id: cohort_id) if cohort_id
          scope
        end

        def track_report(track, variants)
          previous_take_id = nil
          entries = {}
          variants.each do |variant|
            resolution = resolve(track:, variant:, previous_take_id: previous_take_id)
            pending = pending_cohort_covers(track, variant)
            entries[variant.key] = {
              take_id: resolution.take&.id,
              take_kind: resolution.take&.kind,
              duration_seconds: resolution.take&.duration_seconds,
              status: resolution.status,
              reason: resolution.reason,
              cohort_id: variant.style_cohort_id,
              cohort_name: variant.style_cohort.name,
              needs_segmentation: pending.map(&:id)
            }
            previous_take_id = resolution.take&.id
          end
          {
            position: track.position,
            work_id: track.work_id,
            work_title: track.work.title,
            work_slug: track.work.slug,
            base_take_id: track.base_take_id,
            variants: entries
          }
        end

        # Cover takes in the variant's cohort that exist but are not ready —
        # segmenting one upgrades this track from fallback to matched.
        def pending_cohort_covers(track, variant)
          Triptych::Take.where(work_id: track.work_id, kind: "cover",
                               style_cohort_id: variant.style_cohort_id)
                        .where.not(segment_status: "ready")
        end
      end
    end
  end
end
