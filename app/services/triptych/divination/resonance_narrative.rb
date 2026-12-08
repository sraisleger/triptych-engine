# frozen_string_literal: true

module Triptych
  module Divination
    # Builds the deterministic interpretive copy shown by the almanac's
    # resonance panel. The piece is deliberately honest about the missing or
    # empty history archive while still giving the live novelty hexagram a
    # useful programmatic reading.
    class ResonanceNarrative
      TRIGRAM_PROGRAM_CUES = {
        "Heaven" => {
          impulse: "inexorable momentum",
          texture: "sustained lines, ceremonial scale, and forward pressure"
        },
        "Earth" => {
          impulse: "receptive weight",
          texture: "open space, low centers of gravity, and patient resonance"
        },
        "Thunder" => {
          impulse: "shock initiation",
          texture: "percussive attacks, restless motion, and sudden entrances"
        },
        "Water" => {
          impulse: "descent through danger",
          texture: "dark liquidity, suspense, and undertow"
        },
        "Mountain" => {
          impulse: "stillness at the threshold",
          texture: "restrained pacing, granite endings, and held breath"
        },
        "Fire" => {
          impulse: "clinging illumination",
          texture: "bright edges, flares, and exposed detail"
        },
        "Lake" => {
          impulse: "reflective pleasure",
          texture: "shimmer, social lift, and mirrored melody"
        },
        "Wind" => {
          impulse: "gentle penetration",
          texture: "breath, diffusion, and gradually spreading motion"
        }
      }.freeze

      def initialize(reading:, axes:, date:)
        @reading = reading.to_h
        @axes = axes.to_h
        @date = date.to_date
      end

      def call
        hexagram = hexagram_details
        events = Array(dig_value(@reading, :historical_resonance, :events))

        {
          events: events,
          archive_status: archive_status(events),
          archive_note: archive_note(events),
          hexagram: hexagram,
          interpretation: interpretation_for(hexagram),
          playlist_backstory: playlist_backstory
        }
      end

      private

      def hexagram_details
        novelty = dig_value(@reading, :novelty_hexagram).to_h
        seq = novelty[:hexagram_seq] || novelty["hexagram_seq"]
        dictionary = WritersRoom::Engines::Divination::IChingData.find_by_seq(seq) || {}
        above_name = dictionary[:trigram_above]
        below_name = dictionary[:trigram_below]

        {
          seq: seq,
          name: novelty[:hexagram_name] || novelty["hexagram_name"] || dictionary[:name],
          timewave_position: novelty[:timewave_position] || novelty["timewave_position"],
          timewave_total: novelty[:timewave_total] || novelty["timewave_total"],
          above: above_name,
          below: below_name,
          above_cue: TRIGRAM_PROGRAM_CUES[above_name],
          below_cue: TRIGRAM_PROGRAM_CUES[below_name]
        }
      end

      def interpretation_for(hexagram)
        return nil if hexagram[:name].blank?

        if hexagram[:above_cue] && hexagram[:below_cue]
          "#{hexagram[:name]} is figured as #{hexagram[:above]} above #{hexagram[:below]}: " \
            "#{hexagram[:below_cue][:impulse]} rising into #{hexagram[:above_cue][:impulse]}. " \
            "Read as a programming oracle rather than a cause, the playlist is asked to carry " \
            "#{hexagram[:below_cue][:texture]} toward #{hexagram[:above_cue][:texture]}."
        else
          "#{hexagram[:name]} is the novelty correspondence for this date. Read it as a programming oracle rather than a cause."
        end
      end

      def playlist_backstory
        trend = value_for(:novelty_trend).presence || value_for(:trend).presence || "stable"
        mode = value_for(:mode_bias).presence || "mixed-mode"
        energy = value_for(:energy_target)
        tempo = value_for(:tempo_target)
        arc = value_for(:phase_arc).presence || "a shaped opening, middle, and return"
        moods = Array(value_for(:mood_words)).first(4)
        mood_copy = moods.any? ? " Mood colors: #{moods.join(' / ')}." : ""

        "For #{@date.strftime('%b %-d, %Y')}, that correspondence lands in a #{trend} current: " \
          "#{mode} bias, energy target #{format_decimal(energy)}, tempo target #{format_decimal(tempo)} bpm. " \
          "The broadcast arc is #{arc}.#{mood_copy}"
      end

      def archive_status(events)
        return "resonant" if events.any?

        archive_loaded? ? "no_match" : "missing"
      end

      def archive_note(events)
        if events.any?
          resonance = dig_value(@reading, :historical_resonance).to_h
          anchor = resonance[:anchor_year] || resonance["anchor_year"]
          position = resonance[:timewave_position] || resonance["timewave_position"]
          "Timewave position #{position.presence || '—'} folds into the historical table near #{anchor.presence || 'an undated century'}. These entries are interpretive echoes across the long wave, not anniversaries or claims of causality."
        elsif archive_loaded?
          "No curated events are recorded near this date's timewave coordinate; the novelty hexagram is the live correspondence for this date."
        else
          "The curated century tables are not present in this build, so the year cannot echo through historical events. The novelty hexagram is live; the history shelf is honestly empty."
        end
      end

      def archive_loaded?
        WritersRoom::Engines::Divination::HistoryData.event_count.positive?
      rescue StandardError
        false
      end

      def value_for(key)
        @axes[key] || @axes[key.to_s]
      end

      def dig_value(hash, *path)
        path.reduce(hash) do |memo, key|
          break nil unless memo.respond_to?(:[])

          memo[key] || memo[key.to_s]
        end
      end

      def format_decimal(value)
        number = value.to_f
        number.positive? ? Kernel.format("%.2f", number) : "—"
      end
    end
  end
end
