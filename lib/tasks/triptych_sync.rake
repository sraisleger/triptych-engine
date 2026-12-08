namespace :triptych do
  desc "Sync MED catalog.db into Triptych tables (Works, Takes, Stems)"
  task sync: :environment do
    sync = Triptych::Ingest::MedSync.new
    sync.call
    stats = sync.stats
    puts "MedSync complete:"
    puts "  Takes synced:     #{stats[:takes_synced]}"
    puts "  Stems synced:     #{stats[:stems_synced]}"
    puts "  Stems no parent:  #{stats[:stems_no_parent]}"
    puts "  Parent missing:   #{stats[:stems_parent_missing]}"
    puts "  Skipped unknown:  #{stats[:skipped_unknown_type]}"
    puts "  Works:            #{Triptych::Work.count}"
    puts "  Takes:            #{Triptych::Take.count}"
    puts "  Stems:            #{Triptych::Stem.count}"
    puts "  Style cohorts:    #{Triptych::StyleCohort.count}"
  end

  desc "Run section detection on takes (options: [take_id] [limit=N])"
  task :detect_sections, [:take_id] => :environment do |t, args|
    if args[:take_id]
      take = Triptych::Take.find(args[:take_id])
      result = Triptych::Analysis::SectionDetector.detect(take)
      puts "Take #{take.med_entry_id}: #{result[:sections]} sections (#{result[:error] || 'ok'})"
    else
      limit = ENV['limit']&.to_i
      scope = Triptych::Analysis::SectionDetector.pending_takes
      scope = scope.limit(limit) if limit
      total = scope.count
      puts "Detecting sections for #{total} takes..."

      success = 0
      failed = 0
      errors = []

      scope.find_each.with_index do |take, i|
        result = Triptych::Analysis::SectionDetector.detect(take)
        if result[:error]
          failed += 1
          errors << "#{take.med_entry_id}: #{result[:error]}"
        else
          success += 1
        end
        print "\r[#{i + 1}/#{total}] #{success} ok, #{failed} failed" if (i + 1) % 5 == 0 || i + 1 == total
      end

      puts
      puts "Done: #{success} ok, #{failed} failed"
      unless errors.empty?
        puts "Errors:"
        errors.first(20).each { |e| puts "  #{e}" }
        puts "  ... and #{errors.size - 20} more" if errors.size > 20
      end
      puts "Total sections: #{Triptych::Section.count}"
    end
  end

  desc "Build seam matrix (options: [limit=N] [relation=shift|change|self])"
  task build_seams: :environment do
    limit = ENV['limit']&.to_i
    relation = ENV['relation']

    puts "Building seam matrix#{' (limit=' + limit.to_s + ')' if limit}#{' (' + relation + ')' if relation}..."
    results = Triptych::Analysis::SeamMatrixBuilder.build(limit:, relation:)

    puts "Done: #{results[:built]} built, #{results[:skipped]} skipped, #{results[:errors].size} errors"
    unless results[:errors].empty?
      puts "Errors (first 10):"
      results[:errors].first(10).each { |e| puts "  #{e[:from]}→#{e[:to]}: #{e[:error]}" }
    end
    puts "Total seams: #{Triptych::Seam.count}"
    puts "By grade: #{Triptych::Seam.group(:grade).count}"
    puts "By relation: #{Triptych::Seam.group(:relation).count}"
  end

  desc "Render bridge for a seam (args: seam_id)"
  task :render_bridge, [:seam_id] => :environment do |t, args|
    seam = Triptych::Seam.find(args[:seam_id])
    result = Triptych::Render::BridgeRenderer.render(seam)
    puts "Bridge: #{result[:path] || 'failed'} (#{result[:error] || 'ok'})"
  end

  desc "Clean up bridge files older than N days (default: 30)"
  task clean_bridges: :environment do
    max_age_days = (ENV['days'] || 30).to_i
    bridge_dir = Rails.root.join("storage", "triptych", "bridges")
    count = 0

    if File.directory?(bridge_dir)
      Dir.glob(File.join(bridge_dir, "*")).each do |seam_dir|
        next unless File.directory?(seam_dir)
        bridge_file = File.join(seam_dir, "bridge.m4s")
        if File.exist?(bridge_file) && File.mtime(bridge_file) < max_age_days.days.ago
          FileUtils.rm_rf(seam_dir)
          count += 1
        end
      end
    end

    puts "Cleaned up #{count} bridge directories older than #{max_age_days} days"
  end
end

namespace :triptych do
  namespace :storyboard do
    desc "Seed storyboard boards, anchors and scenes from dream-map YAML"
    task seed: :environment do
      seed = Triptych::Storyboard::Seed.call
      puts "Storyboard seed complete:"
      puts "  Boards:  #{seed.stats[:boards]}"
      puts "  Anchors: #{seed.stats[:anchors]}"
      puts "  Scenes:  #{seed.stats[:scenes]}"
      puts "  Frames:  #{seed.stats[:frames]}"
      puts "  Plates:  #{seed.stats[:plates]}"
      if seed.warnings.any?
        puts "Coverage warnings:"
        seed.warnings.each { |warning| puts "  - #{warning}" }
      end
    end
  end
end
