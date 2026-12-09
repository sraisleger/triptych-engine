# frozen_string_literal: true

module Triptych
  module Radio
    # Schedule — flattens a lane plus its approved breaks into the broadcast
    # order the radio player consumes (spec v0.3 §Broadcast schedule):
    #
    #   [{ kind: "item"|"break", id, title, stream_url, duration_sec, ... }]
    #
    # Rules (defaults tunable in lane settings under "breaks"):
    #   - resolution for a song-anchored slot: channel-scoped approved break
    #     wins over shared; within a gap the next song's "before" break beats
    #     the previous song's "after" break
    #   - at most ONE break per gap
    #   - floating breaks (callsign/commercial) by cadence: on tune-in and
    #     every `callsign_every` items, rotating through the pool in seq order
    #   - at most `talk_short_cap` talk-shorts per pass (one listen)
    #   - only approved breaks air; unvoiced breaks (no asset) stay out of
    #     the schedule entirely so they cannot create silent dead-air slots
    module Schedule
      DEFAULTS = {
        "callsign_every" => 3,
        "tune_in_callsign" => true,
        "talk_short_cap" => 1
      }.freeze

      module_function

      def for(lane)
        settings = DEFAULTS.merge(lane.read_setting("breaks", {}) || {})
        items = lane.items.to_a
        return [] if items.empty?

        breaks = approved_breaks_for(lane)
        slots = []
        talk_shorts = 0
        floating_cursor = 0

        if settings["tune_in_callsign"]
          floating = next_floating(breaks, floating_cursor)
          if floating
            slots << break_slot(floating)
            floating_cursor += 1
          end
        end

        items.each_with_index do |item, idx|
          key = SongKey.for(item)
          # The gap BEFORE this item is contested by the previous song's
          # "after" break and this song's "before" break — before wins.
          anchored = resolve_anchored(breaks, lane, key, "before")
          if anchored.nil? && idx.positive?
            prev_key = SongKey.for(items[idx - 1])
            anchored = resolve_anchored(breaks, lane, prev_key, "after")
          end

          if anchored && slots.last&.dig(:kind) != "break"
            if anchored.kind == "talk_short"
              if talk_shorts < settings["talk_short_cap"]
                slots << break_slot(anchored)
                talk_shorts += 1
              end
            else
              slots << break_slot(anchored)
            end
          elsif idx.positive? && (idx % settings["callsign_every"]).zero? && slots.last&.dig(:kind) != "break"
            floating = next_floating(breaks, floating_cursor)
            if floating
              slots << break_slot(floating)
              floating_cursor += 1
            end
          end

          slots << item_slot(item, idx, key)
        end

        # trailing "after" break of the final song closes the sequence
        final = resolve_anchored(breaks, lane, SongKey.for(items.last), "after")
        if final && slots.last&.dig(:kind) != "break" && (final.kind != "talk_short" || talk_shorts < settings["talk_short_cap"])
          slots << break_slot(final)
        end

        slots
      end

      # Approved breaks relevant to this lane: channel-scoped plus shared.
      def approved_breaks_for(lane)
        Triptych::Radio::Break.approved
                             .where(parent_id: [lane.id, nil, ""])
                             .ordered
                             .to_a
                             .select(&:voiced?)
      end

      # Channel-scoped beats shared. Resolution is per song_key + placement;
      # the caller decides which placement a gap wants.
      def resolve_anchored(breaks, lane, song_key, placement)
        candidates = breaks.select { |b| b.song_key == song_key && b.placement == placement }
        scoped = candidates.select { |b| b.parent_id.to_s == lane.id.to_s }
        (scoped.any? ? scoped : candidates).first
      end

      def next_floating(breaks, cursor)
        pool = breaks.select { |b| b.placement == "floating" }
        return nil if pool.empty?

        pool[cursor % pool.size]
      end

      def item_slot(item, idx, song_key)
        snapshot = item.effective_snapshot
        {
          kind: "item",
          id: item.id,
          title: snapshot["title"],
          stream_url: item.stream_url,
          duration_sec: snapshot["duration_sec"] || snapshot["duration"],
          bpm: snapshot["bpm"],
          time_signature: snapshot["time_signature"],
          key: snapshot["key"],
          genres: snapshot["genres"],
          energy: snapshot["energy"],
          moods: snapshot["moods"],
          vocal_gender: snapshot["vocal_gender"],
          vocal_register: snapshot["vocal_register"],
          vocal_character: snapshot["vocal_character"],
          score: snapshot["almanac_score"] || snapshot["divination_score"],
          reason: snapshot["almanac_reason"] || snapshot["divination_reason"],
          seq: idx,
          song_key: song_key
        }
      end

      def break_slot(brk)
        {
          kind: "break",
          id: brk.id,
          title: brk.name,
          stream_url: brk.stream_url,
          duration_sec: brk.duration_sec,
          break_kind: brk.kind,
          song_key: brk.song_key
        }
      end
    end
  end
end
