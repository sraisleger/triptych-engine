# Seeds the demo album from the three multi-cohort works (album-variants spec
# §6 Phase 1): tracks = mood-im-in, whiskey-sour, suckerpunch; variants A/B/C
# mapped to cohorts with ready cover takes (preferring cohorts shared across
# all three works, then highest coverage).
#
# Usage:   bin/rails runner scripts/seed_demo_album.rb [--reset]
# Safety:  idempotent — exits without changes if the album exists unless
#          --reset is passed, which deletes and recreates it.

class DemoAlbumSeed
  WORK_SLUGS = %w[mood-im-in whiskey-sour suckerpunch].freeze
  ALBUM_SLUG = "demo-album"

  def self.description
    "Seed or reset the Triptych demo album (3 multi-cohort works, 3 cohort variants). " \
      "Run: bin/rails runner scripts/seed_demo_album.rb [--reset]. Destroys the album only with --reset."
  end

  def self.run(reset: false)
    if Triptych::Album.exists?(slug: ALBUM_SLUG)
      existing = Triptych::Album.find_by!(slug: ALBUM_SLUG)
      unless reset
        puts "demo-album already exists (id=#{existing.id}, tracks=#{existing.tracks.count}, " \
             "variants=#{existing.variants.count}) — pass --reset to recreate"
        return existing
      end
      puts "resetting: destroying existing album id=#{existing.id}"
      existing.destroy!
    end

    works = WORK_SLUGS.map { |slug| Triptych::Work.find_by!(slug: slug) }
    ready_cohorts = works.map { |w| w.takes.segmented.where(kind: "cover").where.not(style_cohort_id: nil).distinct.pluck(:style_cohort_id).to_set }

    chosen = choose_cohorts(works, ready_cohorts)
    raise "need at least 1 cohort with a ready cover per work; got coverage: #{chosen.inspect}" if chosen.empty?

    album = Triptych::Album.create!(title: "Demo Album", state: "live")
    works.each_with_index do |work, i|
      album.tracks.create!(work: work, position: i + 1)
    end
    chosen.each_with_index do |(cohort_id, coverage), idx|
      cohort = Triptych::StyleCohort.find(cohort_id)
      key = Triptych::AlbumVariant::KEYS[idx % 3]
      album.variants.create!(key: key, name: "Style #{key} (#{cohort.name})",
                             style_cohort: cohort)
      puts "variant #{key}: cohort #{cohort.slug} (#{cohort.name}) covers #{coverage}/#{works.size} works"
    end
    puts "seeded #{ALBUM_SLUG} id=#{album.id} with #{works.size} tracks, #{chosen.size} variants"
    report = Triptych::Albums::VariantResolver.report(album)
    report[:tracks].each do |t|
      t[:variants].each do |key, v|
        puts "  track#{t[:position]} #{t[:work_slug]} variant #{key}: #{v[:status]} (#{v[:reason]}) take=#{v[:take_id]}"
      end
    end
    album
  end

  # Prefer cohorts whose ready covers span all works (intersection), else the
  # highest-coverage cohorts overall. Returns [[cohort_id, covered_works], ...]
  def self.choose_cohorts(works, ready_cohorts)
    common = ready_cohorts.inject(:&)
    pool = common.size >= 3 ? common : ready_cohorts.inject(:|)
    pool.map { |cid| [cid, ready_cohorts.count { |set| set.include?(cid) }] }
        .sort_by { |cid, coverage| [-coverage, cid] }
        .first(3)
  end
end

DemoAlbumSeed.run(reset: ARGV.include?("--reset"))
