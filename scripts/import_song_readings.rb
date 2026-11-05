#!/usr/bin/env ruby
# frozen_string_literal: true

# Imports curated song readings from prj/song_readings.md into
# triptych_song_readings. Run from the VAMP root:
#
#   bin/rails runner engines/triptych-engine/scripts/import_song_readings.rb
#
# Safe to re-run: upserts by position. Matches works by title slug where
# possible; unmatched works stay NULL (linkable later once the work exists).

class ImportSongReadings
  ENGINE_ROOT = File.expand_path("..", __dir__)
  MARKDOWN = File.join(ENGINE_ROOT, "data/song_readings.md")
  IMAGES_DIR = File.join(ENGINE_ROOT, "app/assets/images")

  def self.description
    <<~DESC
      Purpose: parse prj/song_readings.md (curated per-song tarot readings) and
      upsert them into the triptych_song_readings table, linking works by slug
      where they exist. Warns on any referenced card image missing on disk.
      Usage: bin/rails runner engines/triptych-engine/scripts/import_song_readings.rb
      Safety: additive upsert by position; re-runnable; never deletes rows;
      existing rows for the same position are overwritten with markdown content.
    DESC
  end

  def run
    puts self.class.description
    readings = Triptych::SongReadings::Parser.new.parse(File.read(MARKDOWN))
    puts "Parsed #{readings.size} readings from #{MARKDOWN}\n\n"

    missing = 0
    readings.each do |r|
      missing += warn_missing_images(r)
      record = Triptych::SongReading.find_or_initialize_by(position: r[:position])
      record.assign_attributes(
        title: r[:title],
        hexagram_number: r[:hexagram_number],
        hexagram_name: r[:hexagram_name],
        cards: r[:cards],
        prose: r[:prose],
        work_id: find_work(r[:title])&.id
      )
      record.save!
      puts format("  %2d. %-26s Hex %2d %-28s %d cards  work: %s",
                  r[:position], r[:title], r[:hexagram_number], r[:hexagram_name],
                  r[:cards].size, record.work ? "##{record.work_id} #{record.work.slug}" : "— (unlinked)")
    end

    puts "\nImported #{readings.size} song readings (#{missing} missing card image#{missing == 1 ? '' : 's'})."
  end

  private

  def find_work(title)
    candidates = [title, title.delete("'")].flat_map do |t|
      slug = t.downcase.gsub(/[^a-z0-9]+/, "-").gsub(/\A-|-\z/, "")
      [slug, slug.tr("-", "_")]
    end
    candidates.lazy.map { |s| Triptych::Work.find_by(slug: s) }.find(&:itself)
  end

  def warn_missing_images(reading)
    missing = 0
    reading[:cards].each do |card|
      file = File.join(IMAGES_DIR, card["dir"], "#{card['slug']}#{card['reversed'] ? '-rev' : ''}.webp")
      next if File.exist?(file)
      warn "  MISSING IMAGE: #{card['dir']}/#{card['slug']}#{card['reversed'] ? '-rev' : ''}.webp (#{reading[:title]})"
      missing += 1
    end
    missing
  end
end

ImportSongReadings.new.run
