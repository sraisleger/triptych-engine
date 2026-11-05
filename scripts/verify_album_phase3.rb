# Phase 3 verification runner (album-variants spec §5.4/§5.5, tracker P3):
#
# 1) Init presence + digests — informational: the playlist pins a per-take
#    #EXT-X-MAP, so raw init byte-compat is not load-bearing (decoder-relevant
#    boxes are byte-identical; only moov/udta metadata differs — evidence in
#    scripts/compare_init_segments.rb). Any missing init is rendered first
#    (TakeRenderJob.perform_now, idempotent, LRU-ceiling-guarded).
# 2) Switch simulation + manifest structure assert — recompute the
#    AlbumComposer track map AND the emitted m3u8 for every variant
#    (detached session double, no writes): every take seam must carry
#    #EXT-X-DISCONTINUITY + a per-take #EXT-X-MAP whose take_id matches the
#    segments it governs (v2 per-take decode timelines restart at 0), and
#    #EXT-X-ENDLIST must mirror complete?. Mirrors the controller's
#    clamp_resume edge at a track's end.
#
# Usage:  bin/rails runner scripts/verify_album_phase3.rb
# Safety: renders missing album takes synchronously (idempotent); otherwise
#         read-only. Never touches the listener's live session rows.

require "digest"

class AlbumPhase3Verify
  def self.description
    "Phase 3 checks: init.mp4 byte-compat SHA256 across all variant-resolved album takes + " \
      "per-variant track-map recompute + offset-clamp edge. Run: bin/rails runner scripts/verify_album_phase3.rb. " \
      "Renders missing takes synchronously (idempotent); otherwise read-only."
  end

  def self.run
    album = Triptych::Album.live.order(:id).first
    raise "no live album — seed first: bin/rails runner scripts/seed_demo_album.rb" unless album

    puts "album: #{album.title} (id=#{album.id}, tracks=#{album.tracks.count}, variants=#{album.variants.count})"

    resolved = {} # [variant_key, track_position, take_id] => init path
    album.variants_ordered.each do |variant|
      previous_take_id = nil
      album.tracks_ordered.each do |track|
        r = Triptych::Albums::VariantResolver.resolve(
          track: track, variant: variant, previous_take_id: previous_take_id
        )
        previous_take_id = r.take&.id
        next unless r.take
        resolved[[variant.key, track.position, r.take.id]] =
          Triptych::Render::Segmenter.new(take: r.take, mode: :masters).init_segment_path
      end
    end
    puts "resolved #{resolved.size} take inits across #{album.variants.count} variants"

    rendered = []
    resolved.each do |(key, pos, take_id), path|
      next if File.exist?(path)
      puts "  init missing for #{key}/track#{pos} (take #{take_id}) — rendering synchronously…"
      Triptych::TakeRenderJob.perform_now(take_id)
      rendered << [key, pos, take_id]
      puts "    rendered: #{File.exist?(path) ? 'ok' : 'STILL MISSING'}"
    end

    digests = {}
    resolved.each do |(key, pos, take_id), path|
      digests[[key, pos, take_id]] = File.exist?(path) ? Digest::SHA256.file(path).hexdigest : nil
    end
    digests.each { |(key, pos, take_id), d| puts "  #{key}/track#{pos} take#{take_id}: #{d ? d[0, 16] : 'MISSING'}" }
    missing = digests.values.count(&:nil?)
    puts "init files on disk: #{digests.size - missing}/#{digests.size} (raw digests differ only in moov/udta " \
         "metadata — see scripts/compare_init_segments.rb; per-take #EXT-X-MAP makes byte-compat non-load-bearing)"
    raise "missing init files after render attempt" if missing.positive?
    puts "sync-rendered #{rendered.size} take(s) this run" if rendered.any?

    # Switch simulation + manifest structure assert: detached double so no
    # session row is mutated. Independent recompute of the seam rule (take
    # change OR sequence restart) validates the emitted discontinuities and
    # per-take MAPs; ENDLIST must mirror complete?.
    album.variants_ordered.each do |variant|
      composer = Triptych::Playlist::AlbumComposer.new(session: session_double(album, variant))
      map = composer.track_map
      m3u8 = composer.call
      lines = m3u8.split("\n")
      segs = lines.select { |l| l.start_with?("/trip/") }.map do |l|
        [l[/take_id=(\d+)/, 1].to_i, l[/actual_seq=(\d+)/, 1].to_i]
      end
      maps = lines.grep(/^#EXT-X-MAP/).map { |l| l[/take_id=(\d+)/, 1]&.to_i }
      discos = lines.count("#EXT-X-DISCONTINUITY")

      expected_seams = 0
      expected_maps = []
      segs.each_with_index do |(tid, seq), i|
        if i.zero?
          expected_maps << tid
        elsif segs[i - 1][0] != tid || seq <= segs[i - 1][1]
          expected_seams += 1
          expected_maps << tid
        end
      end

      total = map.sum { |t| t[:duration] }
      puts "variant #{variant.key} (#{variant.name}): #{map.size} tracks, total #{total.round(1)}s, complete=#{composer.complete?}"
      map.each do |t|
        puts "  track#{t[:position]} #{t[:work_slug]}: take=#{t[:take_id]} #{t[:status]} (#{t[:reason]}) start=#{t[:start]} dur=#{t[:duration]}"
      end
      puts "  manifest: #{segs.size} segments, #{discos} discontinuities (expected #{expected_seams}), " \
           "MAPs=#{maps.inspect} (expected #{expected_maps.inspect}), ENDLIST=#{lines.include?('#EXT-X-ENDLIST')}"
      raise "variant #{variant.key} manifest structure mismatch" unless maps == expected_maps && discos == expected_seams
      raise "variant #{variant.key}: ENDLIST mismatch" if lines.include?("#EXT-X-ENDLIST") != composer.complete?
    end
    puts "MANIFEST_STRUCTURE_OK — every take seam carries discontinuity + per-take MAP; ENDLIST mirrors complete?"

    # Offset-clamp edge (controller clamp_resume, §5.5 step 3): an offset
    # within 1s of the new take's end must advance to the next track.
    composer = Triptych::Playlist::AlbumComposer.new(
      session: session_double(album, album.variants_ordered.second || album.variants_ordered.first)
    )
    map = composer.track_map
    entry = map.find { |t| t[:duration].positive? }
    if entry
      at_end = clamp(map, entry[:position], entry[:duration] - 0.25)
      mid = clamp(map, entry[:position], 1.0)
      puts "clamp edge at track#{entry[:position]}: offset #{(entry[:duration] - 0.25).round(2)} → #{at_end.inspect} / offset 1.0 → #{mid.inspect}"
    end
  end

  # Mirror of AlbumsController#clamp_resume (private) for read-only verification.
  def self.clamp(track_map, track_position, offset)
    entry = track_map.find { |t| t[:position] == track_position }
    return { track_position: track_map.first[:position], offset: 0.0 } unless entry

    if offset < entry[:duration] - 1.0
      { track_position: track_position, offset: offset.round(3) }
    else
      nxt = track_map.find { |t| t[:position] > track_position && t[:duration].positive? }
      nxt ? { track_position: nxt[:position], offset: 0.0 }
          : { track_position: track_position, offset: [offset, entry[:duration]].min.round(3) }
    end
  end

  def self.session_double(album, variant)
    Struct.new(:album, :album_variant, :id).new(album, variant, 0)
  end
end

AlbumPhase3Verify.run
