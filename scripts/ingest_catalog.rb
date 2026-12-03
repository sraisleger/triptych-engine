#!/usr/bin/env ruby
# Rebuilds Triptych's media/catalog.db from data/CATALOG.
#
#   ruby scripts/ingest_catalog.rb [--reset] [--no-suno] [--db PATH] [--catalog PATH] [--suno PATH]
#
# Layout expected under --catalog (default data/CATALOG):
#   ALBUMS/<album>/<song>/<masters>        → song entries (release variant)
#   ALBUMS/<album>/<song>/stems/<N Role>.wav → stem entries (role-parsed lineage)
#   ALTS/<song>/<alts>                     → song entries (alt variant)
#   STEMS/<song>/<N Role>.wav              → legacy top-level stems (still read)
#
# Non-destructive: never touches CATALOG files; only writes the catalog DB.
# Idempotent: dedup by SHA-256; safe to re-run after adding files.

# Standalone: stdlib + sqlite3 system gem only (no bundler — services inside
# the host app resolve sqlite3 via the gemspec dependency instead).

ENGINE_ROOT = File.expand_path("..", __dir__)
$LOAD_PATH.unshift(File.join(ENGINE_ROOT, "lib"))

require "triptych/config"
require_relative "../app/services/triptych/ingest/prober"
require_relative "../app/services/triptych/ingest/catalog_db"
require_relative "../app/services/triptych/ingest/suno_index"
require_relative "../app/services/triptych/ingest/catalog_ingest"

def self.description
  <<~DESC
    Purpose: rebuild the Triptych media catalog (media/catalog.db, MED-format
      SQLite) from the new data/CATALOG folder conventions (ALBUMS/ALTS/STEMS),
      matching songs to a Suno library export when available.
    Usage: ruby scripts/ingest_catalog.rb [--reset] [--no-suno] [--db PATH] [--catalog PATH] [--suno PATH]
    Safety: reads CATALOG + Suno export only; writes/deletes only the catalog
      DB. --reset wipes all entries first (schema preserved). Never touches
      audio files. Re-runnable — hash dedup prevents double inserts.
  DESC
end

opts = {
  db: Triptych.config.med_db_path,
  catalog: Triptych.config.catalog_source_dir,
  suno: Triptych.config.suno_export_path,
  reset: false,
  use_suno: true
}

args = ARGV.dup
while args.any?
  case args.shift
  when "--reset"    then opts[:reset] = true
  when "--no-suno"  then opts[:use_suno] = false
  when "--db"       then opts[:db] = args.shift
  when "--catalog"  then opts[:catalog] = args.shift
  when "--suno"     then opts[:suno] = args.shift
  when "-h", "--help"
    puts description
    exit 0
  else
    warn "unknown arg (see --help)"
    exit 1
  end
end

suno_path = opts[:use_suno] && File.exist?(opts[:suno]) ? opts[:suno] : nil
puts "catalog: #{opts[:catalog]}"
puts "db:      #{opts[:db]}"
puts "suno:    #{suno_path || '(skipped)'}"
puts

if opts[:reset]
  db = Triptych::Ingest::CatalogDb.new(db_path: opts[:db])
  db.clear!.close
  puts "wiped #{opts[:db]}"
end

ingest = Triptych::Ingest::CatalogIngest.new(db_path: opts[:db], suno_export: suno_path)
stats = ingest.call(catalog_root: opts[:catalog])

puts
puts "== ingest stats =="
stats.sort.each { |k, v| puts format("  %-24s %d", k, v) }

db = Triptych::Ingest::CatalogDb.new(db_path: opts[:db])
puts
puts "== catalog.db =="
puts "  total entries: #{db.count}"
%w[song stem sample loop take album].each do |t|
  c = db.count(type: t)
  puts "  #{t}: #{c}" if c.positive?
end
db.close
