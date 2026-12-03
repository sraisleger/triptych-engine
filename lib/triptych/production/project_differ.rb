# frozen_string_literal: true

require "time"

module Triptych
  module Production
    # Captures lightweight snapshots of a live REAPER project over Scythe and
    # computes concise human-edit diffs between turns (TAP-022).
    module ProjectDiffer
      module_function

      def snapshot(bridge)
        return empty_snapshot("bridge_unavailable") unless bridge

        tracks_raw = safe_call(bridge, "GetAllTracksInfo")
        tracks_arr = extract_tracks(tracks_raw)

        tempo_raw = safe_call(bridge, "Master_GetTempo")
        tempo = extract_scalar(tempo_raw)&.to_f
        tempo = nil if tempo && tempo <= 0

        proj_name = extract_scalar(safe_call(bridge, "GetProjectName", 0))
        time_sig = extract_time_sig(bridge)

        enriched_tracks = tracks_arr.first(48).map do |t|
          idx = (t["index"] || t[:index]).to_i
          fx_names = Array(t["fx_names"] || t[:fx_names]).map(&:to_s)
          fx_count = t["fx_count"] || t[:fx_count]
          if fx_names.empty? && fx_count.nil?
            fx_count = safe_call(bridge, "TrackFX_GetCount", idx).to_i
            fx_names = (0...[fx_count, 16].min).map do |fi|
              extract_scalar(safe_call(bridge, "TrackFX_GetFXName", idx, fi)).to_s
            end
          else
            fx_count = fx_count.nil? ? fx_names.size : fx_count.to_i
          end

          {
            "index" => idx,
            "name" => (t["name"] || t[:name] || "Track #{idx + 1}").to_s,
            "vol" => round_num(t["vol"] || t[:vol] || t["volume"] || t[:volume] || 1.0, 4),
            "pan" => round_num(t["pan"] || t[:pan] || 0.0, 3),
            "mute" => truthy?(t["mute"] || t[:mute]),
            "solo" => truthy?(t["solo"] || t[:solo]),
            "fx_count" => fx_count,
            "fx_names" => fx_names
          }
        end

        {
          "captured_at" => Time.now.utc.iso8601,
          "online" => true,
          "project_name" => proj_name.presence || "REAPER Project",
          "tempo" => tempo,
          "time_sig" => time_sig,
          "tracks" => enriched_tracks
        }
      rescue StandardError => e
        empty_snapshot(e.message)
      end

      def diff(prev_snap, curr_snap)
        prev = stringify_keys(prev_snap || {})
        curr = stringify_keys(curr_snap || {})

        unless curr["online"]
          return { "changed" => false, "summary_lines" => [], "online" => false }
        end

        if prev.empty? || !prev["online"]
          return {
            "changed" => false,
            "summary_lines" => [],
            "initial" => true,
            "online" => true
          }
        end

        lines = []
        tempo_change = nil
        if prev["tempo"] && curr["tempo"] && (prev["tempo"].to_f - curr["tempo"].to_f).abs >= 0.05
          tempo_change = { "from" => prev["tempo"].to_f, "to" => curr["tempo"].to_f }
          lines << "Tempo: #{prev['tempo'].to_f.round(1)} → #{curr['tempo'].to_f.round(1)} BPM"
        end

        if prev["time_sig"] && curr["time_sig"] && prev["time_sig"] != curr["time_sig"]
          lines << "Time Sig: #{prev['time_sig']} → #{curr['time_sig']}"
        end

        prev_by_name = Array(prev["tracks"]).each_with_object({}) { |t, h| h[track_key(t)] = t }
        curr_by_name = Array(curr["tracks"]).each_with_object({}) { |t, h| h[track_key(t)] = t }

        added = curr_by_name.keys - prev_by_name.keys
        removed = prev_by_name.keys - curr_by_name.keys
        added.each { |k| lines << "Track added: #{curr_by_name[k]['name']}" }
        removed.each { |k| lines << "Track removed: #{prev_by_name[k]['name']}" }

        track_changes = []
        curr_by_name.each do |key, ct|
          pt = prev_by_name[key]
          next unless pt

          deltas = []
          if (pt["vol"].to_f - ct["vol"].to_f).abs >= 0.015
            deltas << "Vol #{to_db(pt['vol'])} → #{to_db(ct['vol'])}"
          end
          if (pt["pan"].to_f - ct["pan"].to_f).abs >= 0.03
            deltas << "Pan #{pt['pan'].to_f.round(2)} → #{ct['pan'].to_f.round(2)}"
          end
          deltas << (ct["mute"] ? "Muted" : "Unmuted") if pt["mute"] != ct["mute"]
          deltas << (ct["solo"] ? "Soloed" : "Unsoloed") if pt["solo"] != ct["solo"]

          if pt["fx_names"] != ct["fx_names"] || pt["fx_count"].to_i != ct["fx_count"].to_i
            added_fx = Array(ct["fx_names"]) - Array(pt["fx_names"])
            removed_fx = Array(pt["fx_names"]) - Array(ct["fx_names"])
            deltas << "FX +[#{added_fx.join(', ')}]" if added_fx.any?
            deltas << "FX -[#{removed_fx.join(', ')}]" if removed_fx.any?
            deltas << "FX count #{pt['fx_count']} → #{ct['fx_count']}" if added_fx.empty? && removed_fx.empty?
          end

          next if deltas.empty?

          track_changes << { "track" => ct["name"], "deltas" => deltas }
          lines << "#{ct['name']}: #{deltas.join(', ')}"
        end

        {
          "changed" => lines.any?,
          "online" => true,
          "summary_lines" => lines,
          "tempo_change" => tempo_change,
          "tracks_added" => added,
          "tracks_removed" => removed,
          "track_changes" => track_changes
        }
      end

      def format_context_note(diff_hash)
        lines = Array(diff_hash&.dig("summary_lines"))
        return nil if lines.empty?

        "[Since last turn, user modified in REAPER:\n#{lines.map { |l| "- #{l}" }.join("\n")}]"
      end

      def empty_snapshot(reason = nil)
        {
          "captured_at" => Time.now.utc.iso8601,
          "online" => false,
          "error" => reason,
          "project_name" => "REAPER Offline",
          "tempo" => nil,
          "time_sig" => nil,
          "tracks" => []
        }
      end

      def safe_call(bridge, fn, *args)
        bridge.call(fn, *args)
      rescue StandardError
        nil
      end

      def extract_tracks(raw)
        return Array(raw["tracks"] || raw[:tracks]) if raw.is_a?(Hash)
        return raw if raw.is_a?(Array)

        []
      end

      def extract_scalar(val)
        case val
        when Hash then val["ret"] || val[:ret] || val["value"] || val[:value] || val["name"] || val[:name]
        when Array then val.last
        else val
        end
      end

      def extract_time_sig(bridge)
        res = safe_call(bridge, "TimeMap_GetTimeSigAtTime", 0, 0.0)
        if res.is_a?(Hash) && (res["num"] || res[:num])
          "#{res['num'] || res[:num]}/#{res['den'] || res[:den] || 4}"
        elsif res.is_a?(Array) && res.size >= 2
          "#{res[0].to_i}/#{res[1].to_i}"
        else
          "4/4"
        end
      end

      def track_key(t)
        "#{t['index']}:#{t['name'].to_s.downcase}"
      end

      def to_db(linear)
        v = linear.to_f
        return "-inf dB" if v <= 0.0001

        format("%+.1f dB", 20.0 * Math.log10(v))
      end

      def round_num(val, digits)
        val.to_f.round(digits)
      end

      def truthy?(val)
        val == true || val.to_s == "1" || val.to_s.casecmp("true").zero?
      end

      def stringify_keys(obj)
        case obj
        when Hash then obj.each_with_object({}) { |(k, v), h| h[k.to_s] = stringify_keys(v) }
        when Array then obj.map { |v| stringify_keys(v) }
        else obj
        end
      end
    end
  end
end
