# frozen_string_literal: true

module Triptych
  module Production
    # Section-aware MIDI generator & REAPER MIDI item pattern reader (TAP-023).
    # Maps Take section names or bar ranges into project seconds and inserts
    # notes via `CreateMIDIItem` + batched `InsertMIDINote` (200 notes/batch).
    class MidiSectionWriter
      NOTE_OFFSETS = {
        "c" => 0, "c#" => 1, "db" => 1, "d" => 2, "d#" => 3, "eb" => 3,
        "e" => 4, "f" => 5, "f#" => 6, "gb" => 6, "g" => 7, "g#" => 8,
        "ab" => 8, "a" => 9, "a#" => 10, "bb" => 10, "b" => 11
      }.freeze

      SCALES = {
        "major" => [0, 2, 4, 5, 7, 9, 11],
        "minor" => [0, 2, 3, 5, 7, 8, 10],
        "dorian" => [0, 2, 3, 5, 7, 9, 10],
        "mixolydian" => [0, 2, 4, 5, 7, 9, 10]
      }.freeze

      def initialize(bridge:, take: nil)
        @bridge = bridge
        @take = take
      end

      def generate!(params)
        p = params.transform_keys(&:to_s)
        bpm = resolve_bpm
        sec_per_beat = 60.0 / bpm
        beats_per_bar = 4.0
        sec_per_bar = sec_per_beat * beats_per_bar

        start_sec, duration_sec = resolve_window(p, sec_per_bar)
        track_index = resolve_or_create_track(p["track_ref"] || "MIDI Synth")

        kind = (p["kind"] || "chord_progression").to_s
        root_midi = parse_root_midi(p["root"] || "C", octave: kind == "bassline" ? 2 : 4)
        scale = SCALES.fetch((p["scale"] || "minor").to_s.downcase, SCALES["minor"])
        bars = [(p["bars"] || 4).to_i, 1].max

        notes = case kind
                when "chord_progression"
                  build_chord_progression(root_midi, scale, bars, sec_per_bar)
                when "arpeggio"
                  build_arpeggio(root_midi, scale, bars, sec_per_beat)
                when "bassline"
                  build_bassline(root_midi, scale, bars, sec_per_beat)
                when "euclidean_drums"
                  hits = (p["hits"] || 5).to_i
                  steps = (p["steps"] || 16).to_i
                  build_euclidean(hits, steps, bars, sec_per_bar)
                else
                  raise ArgumentError, "Unsupported MIDI kind: #{kind}"
                end

        insert_notes!(track_index, start_sec, start_sec + duration_sec, notes)

        {
          ok: true,
          kind: kind,
          track_index: track_index,
          start_sec: start_sec.round(3),
          end_sec: (start_sec + duration_sec).round(3),
          bpm: bpm,
          notes_inserted: notes.size
        }
      end

      # Reads MIDI notes back out of an existing REAPER MIDI item so the agent
      # can inspect, transpose, or vary the producer's hand-edited pattern.
      def capture_pattern(track_ref, item_index: 0)
        track_index = resolve_existing_track(track_ref)
        count_res = @bridge.call("MIDI_CountEvts", track_index, item_index)
        note_count = if count_res.is_a?(Hash)
                       (count_res["notes"] || count_res[:notes] || count_res["ret"] || 0).to_i
                     else
                       count_res.to_i
                     end

        notes = (0...[note_count, 256].min).map do |ni|
          raw = @bridge.call("MIDI_GetNote", track_index, item_index, ni)
          normalize_captured_note(raw, ni)
        end

        {
          ok: true,
          track_index: track_index,
          item_index: item_index,
          note_count: notes.size,
          notes: notes
        }
      end

      private

      def resolve_bpm
        if @take&.bpm.to_f > 0
          @take.bpm.to_f
        else
          t = @bridge.call("Master_GetTempo").to_f
          t > 0 ? t : 120.0
        end
      rescue StandardError
        120.0
      end

      def resolve_window(p, sec_per_bar)
        bars = [(p["bars"] || 4).to_i, 1].max
        if p["section_name"].present? && @take&.respond_to?(:sections)
          needle = p["section_name"].to_s.downcase
          sec = @take.sections.find { |s| (s.label.presence || s.kind.to_s).downcase.include?(needle) }
          if sec
            start_s = sec.respond_to?(:start_time) && sec.start_time ? sec.start_time.to_f : sec.try(:start_sec).to_f
            dur_s = if sec.respond_to?(:duration) && sec.duration.to_f > 0
                      sec.duration.to_f
                    elsif sec.respond_to?(:end_time) && sec.end_time.to_f > start_s
                      sec.end_time.to_f - start_s
                    else
                      bars * sec_per_bar
                    end
            return [start_s, dur_s]
          end
        end

        start_bar = [(p["start_bar"] || 1).to_i, 1].max
        [(start_bar - 1) * sec_per_bar, bars * sec_per_bar]
      end

      def resolve_existing_track(track_ref)
        return track_ref.to_i if track_ref.is_a?(Integer) || track_ref.to_s.match?(/\A\d+\z/)

        raw = @bridge.call("GetAllTracksInfo")
        tracks = raw.is_a?(Hash) ? Array(raw["tracks"] || raw[:tracks]) : Array(raw)
        needle = track_ref.to_s.strip.downcase
        hit = tracks.find { |t| (t["name"] || t[:name]).to_s.strip.downcase == needle } ||
              tracks.find { |t| (t["name"] || t[:name]).to_s.strip.downcase.include?(needle) }
        raise ArgumentError, "Track not found: #{track_ref.inspect}" unless hit

        (hit["index"] || hit[:index]).to_i
      end

      def resolve_or_create_track(track_ref)
        resolve_existing_track(track_ref)
      rescue ArgumentError
        idx = @bridge.call("CountTracks", 0).to_i
        @bridge.call("InsertTrackAtIndex", idx, true)
        @bridge.call("GetSetMediaTrackInfo_String", idx, "P_NAME", track_ref.to_s, true)
        idx
      end

      def parse_root_midi(root_str, octave: 4)
        key = root_str.to_s.strip.downcase.gsub(/[^a-g#b]/, "")
        semi = NOTE_OFFSETS.fetch(key, 0)
        ((octave + 1) * 12) + semi
      end

      def build_chord_progression(root, scale, bars, sec_per_bar)
        degrees = [0, 5, 3, 4] # i - VI - iv - v (or I - vi - IV - V)
        notes = []
        bars.times do |bar|
          deg = degrees[bar % degrees.size]
          chord_root = root + scale[deg % scale.size]
          [0, 2, 4].each do |step|
            interval = scale[(deg + step) % scale.size] - scale[deg % scale.size]
            interval += 12 if interval.negative?
            notes << { pitch: chord_root + interval, start: bar * sec_per_bar, length: sec_per_bar * 0.92, velocity: 88, channel: 0 }
          end
        end
        notes
      end

      def build_arpeggio(root, scale, bars, sec_per_beat)
        step_sec = sec_per_beat / 2.0 # 8th-note arp
        pattern = [0, 2, 4, 7, 4, 2, 0, 4]
        notes = []
        (bars * 8).times do |i|
          deg = pattern[i % pattern.size]
          oct = (deg / scale.size) * 12
          pitch = root + scale[deg % scale.size] + oct
          notes << { pitch: pitch, start: i * step_sec, length: step_sec * 0.85, velocity: 92, channel: 0 }
        end
        notes
      end

      def build_bassline(root, scale, bars, sec_per_beat)
        degrees = [0, 5, 3, 4]
        notes = []
        bars.times do |bar|
          deg = degrees[bar % degrees.size]
          pitch = root + scale[deg % scale.size]
          [0.0, 1.5, 2.0, 3.0].each do |beat|
            notes << { pitch: pitch, start: (bar * 4 + beat) * sec_per_beat, length: sec_per_beat * 0.45, velocity: 100, channel: 0 }
          end
        end
        notes
      end

      def build_euclidean(hits, steps, bars, sec_per_bar)
        steps = [steps, 1].max
        hits = [[hits, 0].max, steps].min
        step_sec = sec_per_bar / steps.to_f
        notes = []
        bars.times do |bar|
          steps.times do |s|
            next unless ((s * hits) % steps) < hits

            notes << { pitch: 36, start: (bar * sec_per_bar) + (s * step_sec), length: step_sec * 0.5, velocity: 105, channel: 9 }
          end
        end
        notes
      end

      def insert_notes!(track_index, start_sec, end_sec, notes)
        item = @bridge.call("CreateMIDIItem", track_index, start_sec, end_sec)
        item_index = item.is_a?(Hash) ? (item["item_index"] || item[:item_index]).to_i : item.to_i

        notes.each_slice(200) do |slice|
          calls = slice.map do |n|
            {
              fn: "InsertMIDINote",
              args: [track_index, item_index, n[:pitch], n[:start], n[:length], n[:velocity], n[:channel]]
            }
          end
          if @bridge.respond_to?(:call_batch)
            @bridge.call_batch(calls)
          else
            calls.each { |c| @bridge.call(c[:fn], *c[:args]) }
          end
        end
      end

      def normalize_captured_note(raw, idx)
        if raw.is_a?(Hash)
          {
            "index" => idx,
            "pitch" => (raw["pitch"] || raw[:pitch] || 60).to_i,
            "start" => (raw["start"] || raw[:start] || raw["startppqpos"] || 0.0).to_f,
            "length" => (raw["length"] || raw[:length] || 0.5).to_f,
            "velocity" => (raw["velocity"] || raw[:velocity] || raw["vel"] || 100).to_i
          }
        else
          { "index" => idx, "raw" => raw }
        end
      end
    end
  end
end
