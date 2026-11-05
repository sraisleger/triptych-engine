module Triptych
  # Read-only collection rollup for the /trip/catalog dashboard.
  #
  # Per work: take counts by kind, ready count, cover-cohort coverage (the
  # album-variant ladder — variant resolution prefers ready COVER takes per
  # the album-variants spec), stem coverage, master locality (lstat only —
  # never touches the cold drive), and LIKED-/TOP- designation.
  #
  # Buckets (what a work needs to reach 3 ready variants):
  #   album_ready       — >= 3 ready cover cohorts already
  #   renders_available — >= 3 cover cohorts exist, some unrendered (free wins,
  #                       no downloads needed)
  #   needs_covers      — fewer than 3 cover cohorts on disk (Suno downloads)
  #
  # Lens scopes (tabs): all / album_ready / renders_available / needs_covers /
  # with_stems / no_cohorts.
  class CatalogReport
    DESIGNATED = /\A(LIKED|TOP)-/i
    COLD_ROOT = "/media/scott/arcane/"
    ROW_LIMIT = 250

    Row = Data.define(:work, :takes, :ready, :kinds, :ready_cohort_ids, :cover_cohort_ids,
                      :stems, :local_masters, :master_count, :designated, :bucket,
                      :covers_needed, :renders_needed)

    SCOPE_RANK = { album_ready: 0, renders_available: 1, needs_covers: 2 }.freeze
    SCOPES = %w[all album_ready renders_available needs_covers with_stems no_cohorts].freeze

    def self.call(scope: "all")
      new(scope).call
    end

    def initialize(scope)
      @scope = SCOPES.include?(scope.to_s) ? scope.to_s : "all"
    end

    def call
      take_counts   = Triptych::Take.group(:work_id).count
      ready_counts  = Triptych::Take.segmented.group(:work_id).count
      stem_counts   = Triptych::Stem.joins(:take).group("triptych_takes.work_id").count
      kinds_by_work = group_pairs(Triptych::Take.group(:work_id, :kind).count)
      cover_all     = cover_pairs(segmented: false)
      cover_ready   = cover_pairs(segmented: true)

      ready_by_work = Hash.new { |h, k| h[k] = [] }
      cover_ready.each { |w, c| ready_by_work[w] << c }
      covers_by_work = Hash.new { |h, k| h[k] = [] }
      cover_all.each { |w, c| covers_by_work[w] << c }

      paths_by_work = Hash.new { |h, k| h[k] = [] }
      Triptych::Take.pluck(:work_id, :master_path).each { |w, p| paths_by_work[w] << p }

      rows = Triptych::Work.all.map do |work|
        build_row(work, take_counts, ready_counts, stem_counts, kinds_by_work,
                  ready_by_work, covers_by_work, paths_by_work[work.id])
      end
      rows.sort_by! { |r| [SCOPE_RANK.fetch(r.bucket, 3), -r.ready_cohort_ids.size,
                           -r.cover_cohort_ids.size, -r.takes, r.work.slug.to_s] }

      scoped = rows_for(rows)
      {
        scope: @scope,
        stats: stats(rows, paths_by_work),
        rows: scoped.first(ROW_LIMIT),
        total: scoped.size,
        truncated: scoped.size > ROW_LIMIT,
        cohorts: Triptych::StyleCohort.all.to_h { |c| [c.id, c.name] }
      }
    end

    private

    def cover_pairs(segmented:)
      scope = Triptych::Take.where(kind: "cover").where.not(style_cohort_id: nil)
      scope = scope.segmented if segmented
      scope.distinct.pluck(:work_id, :style_cohort_id)
    end

    def group_pairs(counts)
      out = Hash.new { |h, k| h[k] = Hash.new(0) }
      counts.each { |(w, k), n| out[w][k] = n }
      out
    end

    def build_row(work, take_counts, ready_counts, stem_counts, kinds_by_work,
                  ready_by_work, covers_by_work, paths)
      wid = work.id
      master_count = paths.count { |p| p && !p.empty? }
      ready_c = ready_by_work[wid]
      cover_c  = covers_by_work[wid]
      covers_needed  = [3 - cover_c.size, 0].max
      renders_needed = [[cover_c.size, 3].min - ready_c.size, 0].max
      bucket =
        if ready_c.size >= 3
          :album_ready
        elsif cover_c.size >= 3
          :renders_available
        else
          :needs_covers
        end

      Row.new(
        work: work,
        takes: take_counts[wid] || 0,
        ready: ready_counts[wid] || 0,
        kinds: kinds_by_work[wid] || {},
        ready_cohort_ids: ready_c,
        cover_cohort_ids: cover_c,
        stems: stem_counts[wid] || 0,
        local_masters: paths.count { |p| local_file?(p) },
        master_count: master_count,
        designated: paths.count { |p| p && File.basename(p) =~ DESIGNATED },
        bucket: bucket,
        covers_needed: covers_needed,
        renders_needed: renders_needed
      )
    end

    def rows_for(rows)
      case @scope
      when "all" then rows
      when "with_stems" then rows.select { |r| r.stems.positive? }
      when "no_cohorts" then rows.select { |r| r.cover_cohort_ids.empty? }
      else rows.select { |r| r.bucket == @scope.to_sym }
      end
    end

    def stats(rows, paths_by_work)
      stem_take_ids = Triptych::Stem.distinct.pluck(:take_id).to_set
      ready_paths = Triptych::Take.segmented.pluck(:id, :master_path)
      all_paths = paths_by_work.values.flatten
      {
        works: rows.size,
        takes: all_paths.size,
        ready: ready_paths.size,
        album_ready: rows.count { |r| r.bucket == :album_ready },
        renders_available: rows.count { |r| r.bucket == :renders_available },
        needs_covers: rows.count { |r| r.bucket == :needs_covers },
        with_stems_works: rows.count { |r| r.stems.positive? },
        no_cohorts_works: rows.count { |r| r.cover_cohort_ids.empty? },
        stem_takes: stem_take_ids.size,
        ready_without_stems: ready_paths.count { |id, _| !stem_take_ids.include?(id) },
        ready_without_stems_local: ready_paths.count do |id, p|
          !stem_take_ids.include?(id) && local_file?(p)
        end,
        designated_takes: all_paths.count { |p| p && File.basename(p) =~ DESIGNATED },
        local_master_takes: all_paths.count { |p| local_file?(p) },
        cold_only_works: rows.count { |r| r.takes.positive? && r.local_masters.zero? }
      }
    end

    # lstat never follows symlinks, so cold-drive dests are classified without
    # touching the drive — a hiccupping mount can't stall the dashboard.
    # Paths that point straight at the mounted cold drive are regular files
    # there, so exclude them by prefix.
    def local_file?(path)
      return false if path.nil? || path.empty? || path.start_with?(COLD_ROOT)
      File.lstat(path).file?
    rescue Errno::ENOENT, Errno::EACCES, Errno::ENOTDIR
      false
    end
  end
end
