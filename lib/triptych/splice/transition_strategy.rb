module Triptych
  module Splice
    class TransitionStrategy
      # Transition techniques catalog — each defines how to bridge
      # between two sections that don't naturally flow together.
      #
      # Key: the incompatibility type between adjacent sections
      # Value: array of strategies, ordered by preference (best first)

      STRATEGIES = {
        meter_change: [
          { name: :cymbal_choke,       technique: "stop_on_downbeat",     duration_range: [0.5, 1.5], requires: :drum_stem,   description: "Hard stop on last downbeat of outgoing, cymbal choke rings out, drop into new meter" },
          { name: :silence_break,      technique: "dead_stop",            duration_range: [0.8, 2.0], requires: nil,          description: "Full stop, 1-2s of silence, cold entry into new meter" },
          { name: :percussion_bridge,  technique: "fill_loop",            duration_range: [2.0, 4.0], requires: :drum_stem,   description: "Loop a percussion fill from outgoing as a tempo-free bridge, then drop new meter" },
          { name: :feedback_wash,      technique: "amp_feedback_hold",    duration_range: [1.5, 3.0], requires: :guitar_stem, description: "Hold out last chord, let amp feedback swell, cut on peak into new meter" },
        ],

        tempo_shift: [
          { name: :beat_doubling,      technique: "gradual_accel",        duration_range: [4.0, 8.0], requires: nil,          description: "Gradually double-time beats over 4-8 bars to reach new tempo" },
          { name: :half_time_drop,     technique: "instant_half_time",    duration_range: [0.0, 0.0], requires: nil,          description: "Instant switch — outgoing ends on downbeat, incoming enters at half/double tempo" },
          { name: :rhythmic_crossover, technique: "polyrhythm_bridge",    duration_range: [2.0, 4.0], requires: :drum_stem,   description: "Layer incoming drum pattern over outgoing tail for 2-4 bars, then crossfade" },
          { name: :silence_break,      technique: "dead_stop",            duration_range: [0.8, 2.0], requires: nil,          description: "Full stop, brief silence, cold entry at new tempo" },
        ],

        key_clash: [
          { name: :key_shift_ramp,     technique: "semitone_ramp",        duration_range: [2.0, 4.0], requires: nil,          description: "Pitch-shift outgoing tail up/down by semitones over 2-4s to reach incoming key" },
          { name: :feedback_wash,      technique: "amp_feedback_hold",    duration_range: [1.5, 3.0], requires: :guitar_stem, description: "Hold outgoing chord, let feedback mask the key, cut into new key" },
          { name: :silence_break,      technique: "dead_stop",            duration_range: [0.5, 1.5], requires: nil,          description: "Brief silence, cold entry in new key" },
          { name: :root_pedal,         technique: "drone_bridge",         duration_range: [2.0, 4.0], requires: :bass_stem,   description: "Hold root note from outgoing as pedal, layer incoming harmony over it" },
        ],

        feel_change: [
          { name: :stem_isolation,     technique: "strip_to_single_stem", duration_range: [2.0, 4.0], requires: nil,          description: "Crossfade down to one stem (e.g. vocals only), then bring in new feel" },
          { name: :filter_sweep,       technique: "lowpass_sweep",        duration_range: [2.0, 4.0], requires: nil,          description: "Apply lowpass filter sweep on outgoing, cut filter on incoming entry" },
          { name: :silence_break,      technique: "dead_stop",            duration_range: [0.5, 1.0], requires: nil,          description: "Brief stop, cold entry into new feel" },
        ],

        incompatible: [
          { name: :silence_break,      technique: "dead_stop",            duration_range: [1.0, 3.0], requires: nil,          description: "Full stop — the universal fallback. Let the silence do the work." },
        ],
      }.freeze

      # Compatibility matrix — when is a transition needed?
      METER_COMPATIBILITY = {
        ['4/4', '4/4'] => :compatible,
        ['6/8', '6/8'] => :compatible,
        ['3/4', '3/4'] => :compatible,
        ['4/4', '6/8'] => :meter_change,
        ['6/8', '4/4'] => :meter_change,
        ['4/4', '3/4'] => :meter_change,
        ['3/4', '4/4'] => :meter_change,
        ['6/8', '3/4'] => :meter_change,
        ['3/4', '6/8'] => :meter_change,
      }.freeze

      TEMPO_COMPATIBILITY_THRESHOLD = 0.15  # 15% BPM difference = tempo shift
      KEY_COMPATIBILITY = {
        same: :compatible,
        relative_minor: :compatible,
        relative_major: :compatible,
        perfect_fourth: :key_clash,
        tritone: :key_clash,
        other: :key_clash,
      }.freeze

      def assess(from_track, to_track)
        issues = []

        # Meter check
        from_meter = from_track[:time_signature] || from_track['time_signature'] || '4/4'
        to_meter = to_track[:time_signature] || to_track['time_signature'] || '4/4'
        meter_issue = METER_COMPATIBILITY[[from_meter, to_meter]]
        issues << meter_issue if meter_issue && meter_issue != :compatible

        # Tempo check
        from_bpm = (from_track[:bpm] || from_track['bpm']).to_f
        to_bpm = (to_track[:bpm] || to_track['bpm']).to_f
        if from_bpm > 0 && to_bpm > 0
          ratio = (to_bpm - from_bpm).abs / from_bpm
          if ratio > TEMPO_COMPATIBILITY_THRESHOLD
            issues << :tempo_shift
          end
        end

        # Key check (if available)
        from_key = from_track[:key_signature] || from_track['key_signature']
        to_key = to_track[:key_signature] || to_track['key_signature']
        if from_key && to_key && from_key != to_key
          key_relation = classify_key_relation(from_key, to_key)
          key_issue = KEY_COMPATIBILITY[key_relation]
          issues << key_issue if key_issue && key_issue != :compatible
        end

        # Feel check (if style tags available)
        from_style = from_track[:style] || from_track['style']
        to_style = to_track[:style] || to_track['style']
        if from_style && to_style && from_style != to_style
          issues << :feel_change
        end

        issues.uniq
      end

      def needs_transition?(from_track, to_track)
        issues = assess(from_track, to_track)
        !issues.empty?
      end

      def recommend(from_track, to_track)
        issues = assess(from_track, to_track)

        return nil if issues.empty?

        # Pick the most severe issue first
        priority = %i[meter_change tempo_shift key_clash feel_change incompatible]
        primary = priority.find { |p| issues.include?(p) }

        strategies = STRATEGIES[primary] || STRATEGIES[:incompatible]

        # Filter by available stems
        available = available_stems(from_track)
        usable = strategies.select do |s|
          s[:requires].nil? || available.include?(s[:requires])
        end

        # Fallback to silence_break if nothing else works
        usable = STRATEGIES[:incompatible] if usable.empty?

        {
          primary_issue: primary,
          all_issues: issues,
          strategy: usable.first,
          alternatives: usable[1..],
          from_meter: from_track[:time_signature] || from_track['time_signature'] || '4/4',
          to_meter: to_track[:time_signature] || to_track['time_signature'] || '4/4',
          from_bpm: (from_track[:bpm] || from_track['bpm']).to_f,
          to_bpm: (to_track[:bpm] || to_track['bpm']).to_f,
        }
      end

      def build_bridge(from_track, to_track, position_seconds = nil)
        rec = recommend(from_track, to_track)
        return nil unless rec

        strategy = rec[:strategy]
        duration = strategy[:duration_range]
        mid = (duration[0] + duration[1]) / 2.0

        {
          type: :transition,
          technique: strategy[:technique],
          name: strategy[:name],
          duration_seconds: mid,
          position: position_seconds,
          from_track_id: from_track[:id] || from_track['id'],
          to_track_id: to_track[:id] || to_track['id'],
          primary_issue: rec[:primary_issue],
          all_issues: rec[:all_issues],
          requires_stem: strategy[:requires],
          description: strategy[:description],
        }
      end

      private

      def available_stems(track)
        stems = track[:stems] || track['stems'] || []
        types = stems.map { |s| s[:type] || s['type'] }.compact
        result = []
        result << :drum_stem if types.any? { |t| t.match?(/drum|percussion/i) }
        result << :bass_stem if types.any? { |t| t.match?(/bass/i) }
        result << :guitar_stem if types.any? { |t| t.match?(/guitar/i) }
        result << :vocal_stem if types.any? { |t| t.match?(/vocal/i) }
        result
      end

      def classify_key_relation(from_key, to_key)
        return :same if from_key == to_key

        from_note = extract_note(from_key)
        to_note = extract_note(to_key)
        return :other unless from_note && to_note

        # Check relative minor/major (3 semitones)
        interval = (to_note - from_note) % 12
        from_is_minor = from_key.match?(/m|min/i)
        to_is_minor = to_key.match?(/m|min/i)

        if from_is_minor != to_is_minor && [3, 9].include?(interval)
          :relative_minor
        elsif interval == 5 || interval == 7
          :perfect_fourth
        elsif interval == 6
          :tritone
        else
          :other
        end
      end

      def extract_note(key)
        note_map = { 'C' => 0, 'C#' => 1, 'Db' => 1, 'D' => 2, 'D#' => 3, 'Eb' => 3,
                     'E' => 4, 'F' => 5, 'F#' => 6, 'Gb' => 6, 'G' => 7, 'G#' => 8,
                     'Ab' => 8, 'A' => 9, 'A#' => 10, 'Bb' => 10, 'B' => 11 }
        key.to_s.match(/^([A-G][#b]?)/)
        note_map[$1]
      end
    end
  end
end
