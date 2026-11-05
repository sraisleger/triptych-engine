# frozen_string_literal: true

# Render v2 segments for every take with segment_status="ready".
#
# Run while the cold drive is mounted: masters resolve via feed-moved real
# files, the Sep-1 offload symlinks (catalog/media -> /media/scott/arcane),
# or direct storage_path. The resulting v2 segments land LOCALLY under
# storage/triptych/segments/, so playback (and the segment-boundary pop fix)
# survives the drive being unplugged.
#
# Usage:
#   bin/rails runner scripts/render_v2_ready_takes.rb
#
# Safety:
#   Idempotent — Segmenter#call skips takes that are already fresh v2
#   (PIPELINE_VERSION digests). Safe to re-run after interruptions; renders
#   run sequentially. Logs to log/v2_render_ready.log.

def self.description
  "Batch-render v2 segments for ready takes (masters mode). Requires " \
    "masters reachable (cold drive mounted, feed-moved files, or symlinks). " \
    "Idempotent; sequential; logs per-take results."
end

LOG = Rails.root.join("log", "v2_render_ready.log")

def log(line)
  msg = "[#{Time.now.strftime('%F %T')}] #{line}"
  puts msg
  File.open(LOG, "a") { |f| f.puts msg }
end

takes = Triptych::Take.where(segment_status: "ready").order(:updated_at)
log "render_v2_ready_takes: start — #{takes.count} ready takes"
ok = 0
failed = 0
takes.each_with_index do |take, i|
  result = Triptych::Render::Segmenter.new(take: take, mode: :masters).call
  if result[:error]
    failed += 1
    log "FAIL #{i + 1}/#{takes.count} take=#{take.med_entry_id} #{take.id}: #{result[:error]}"
  else
    ok += 1
    log "OK   #{i + 1}/#{takes.count} take=#{take.med_entry_id} #{take.id} segments=#{result[:count]}"
  end
end
log "DONE: ok=#{ok} failed=#{failed}"
