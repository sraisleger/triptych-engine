module Triptych
  module Albums
    # Applies the AlbumMaker HTML form to an album (spec §6 Phase 4): title,
    # ordered track selection (positions[work_id] => position, blank = skip),
    # per-track base overrides (overrides[work_id] => take_id), and the three
    # variant rows (A/B/C => name + style cohort). Raises ArgumentError with
    # an honest message on bad input; all writes happen in one transaction so
    # a failure leaves the album exactly as it was.
    #
    # Inputs are plain string-keyed hashes (the controller unwraps params
    # once), so the form flow is runner-testable without a request context.
    class FormApply
      KEYS = Triptych::AlbumVariant::KEYS

      def self.call(album:, title:, positions:, overrides:, variants:)
        title = title.to_s.strip
        raise ArgumentError, "album needs a title" if title.blank?

        selected = positions.to_h.select { |_work_id, pos| pos.to_s.strip.present? }
        raise ArgumentError, "pick at least one track — number the works you want" if selected.empty?
        raise ArgumentError, "positions must be positive whole numbers" if selected.values.any? { |p| p.to_i < 1 }

        works = Triptych::Work.where(id: selected.keys).index_by(&:id)
        missing_works = selected.keys.map(&:to_i) - works.keys
        raise ArgumentError, "unknown work in selection: #{missing_works.join(', ')}" if missing_works.any?

        ordered = selected.sort_by { |_work_id, pos| pos.to_i }
        ordered.each_cons(2) do |(_wid_a, pos_a), (_wid_b, pos_b)|
          raise ArgumentError, "position #{pos_a} used twice — each track needs its own number" if pos_a.to_i == pos_b.to_i
        end

        variant_rows = variants.to_h.slice(*KEYS)
        missing = KEYS - variant_rows.keys
        raise ArgumentError, "variants #{missing.join(', ')} missing name + cohort" if missing.any?

        cohorts = {}
        variant_rows.each do |key, row|
          row = row.to_h
          name = row["name"].to_s.strip
          raise ArgumentError, "variant #{key} needs a name" if name.blank?
          cohort_id = row["style_cohort_id"].to_s.presence
          raise ArgumentError, "variant #{key} needs a style cohort" unless cohort_id
          cohort = Triptych::StyleCohort.find_by(id: cohort_id)
          raise ArgumentError, "variant #{key}: unknown cohort ##{cohort_id}" unless cohort
          cohorts[key] = { name: name, cohort: cohort }
        end

        # Savepoint-isolated: a mid-write failure rolls back only this form's
        # writes, even when called inside an outer transaction.
        Triptych::Album.transaction(requires_new: true) do
          album.title = title
          album.state = "live"
          album.save!

          album.tracks.destroy_all
          ordered.each_with_index do |(work_id, _pos), idx|
            take_id = overrides.to_h[work_id.to_s].to_s.presence
            base_take = take_id ? Triptych::Take.find_by(id: take_id) : nil
            if take_id && !base_take
              raise ArgumentError, "unknown override take ##{take_id} for #{works[work_id.to_i].title}"
            end
            album.tracks.create!(work: works[work_id.to_i], position: idx + 1, base_take: base_take)
          end

          variant_rows.each_key do |key|
            variant = album.variants.find_or_initialize_by(key: key)
            variant.update!(name: cohorts[key][:name], style_cohort: cohorts[key][:cohort])
          end
        end
        album
      end
    end
  end
end
