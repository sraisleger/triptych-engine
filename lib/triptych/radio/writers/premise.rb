# frozen_string_literal: true

module Triptych
  module Radio
    module Writers
      class Premise
        TARGET_PHASES = %w[midpoint falling_action].freeze

        class << self
          def for(lane:, item: nil, premise: nil)
            selected_item = item || select_item(lane)
            phase = phase_for(lane, selected_item)
            base = {
              item: selected_item,
              song_key: selected_item && Triptych::Radio::SongKey.for(selected_item),
              arc_phase: phase
            }

            if premise.to_s.strip.present?
              return base.merge(text: premise.to_s.strip, source: "operator")
            end

            tarot = tarot_premise(lane, phase)
            return base.merge(tarot) if tarot

            base.merge(song_premise(lane, selected_item, phase))
          end

          def select_item(lane)
            items = lane.items.to_a
            return nil if items.empty?

            targets = items.select { |item| TARGET_PHASES.include?(phase_for(lane, item)) }
            pool = targets.presence || [items[items.size / 2]]
            offset = Triptych::Radio::Break.of_kind(:talk_short).channel_scoped(lane.id).count
            pool[offset % pool.size]
          end

          def phase_for(lane, item)
            items = lane.items.to_a
            idx = items.index { |candidate| candidate.id.to_s == item&.id.to_s } || 0
            Triptych::Radio::ChannelArc.phase_for(idx, items.size)
          end

          def tarot_premise(lane, phase)
            return nil unless defined?(::WritersRoom::Engines::Tarot::StaticStorylines)

            data = lane.data_hash
            card_name = data["anchor_card"].presence || data.dig("spread", "anchor_card").presence || data.dig("spread", "cards", 0, "name")
            return nil if card_name.blank?

            alignment = data.dig("spread", "alignment").presence&.to_sym
            storyline = ::WritersRoom::Engines::Tarot::StaticStorylines.storyline_for(card_name, alignment)
            return nil unless storyline

            path = storyline[:selected_path] || storyline["selected_path"] || {}
            text = [
              "#{storyline[:title]}: #{storyline[:conflict]}",
              path[:narrative],
              ("Subtext: #{path[:subtext]}" if path[:subtext].present?),
              "Shape it as a short radio conversation in the #{phase.humanize} of the channel arc."
            ].compact.join(" ")

            {
              text: text,
              source: "tarot_static_storyline",
              card_name: card_name,
              alignment: alignment.to_s
            }
          end

          def song_premise(lane, item, phase)
            if item.nil?
              return {
                text: "The station host and a caller pause in the #{phase.humanize} of #{lane.name}, comparing what the channel has been circling around and what the next song might finally say plainly.",
                source: "channel_arc"
              }
            end

            lore = quiet_lore(item)
            return quiet_premise(lane, item, phase, lore) if Triptych::Radio::SongLore.present?(lore)

            snap = item.effective_snapshot.to_h
            title = snap["title"].presence || item.name.presence || "the song"
            moods = Array(snap["moods"]).presence
            genres = Array(snap["genres"]).presence
            themes = semantic_themes(item)
            details = []
            details << "moods of #{moods.to_sentence}" if moods
            details << "genres of #{genres.to_sentence}" if genres
            details << "themes of #{themes.to_sentence}" if themes.present?
            detail_text = details.presence ? " with #{details.join(', ')}" : ""

            {
              text: "In the #{phase.humanize} of #{lane.name}, the station host and a caller unpack \"#{title}\"#{detail_text}: what the song is avoiding, what it admits, and why it belongs at this point in the broadcast.",
              source: "song_theme",
              themes: themes
            }
          end

          def quiet_lore(item)
            key = item && Triptych::Radio::SongKey.for(item)
            key.present? ? Triptych::Radio::SongLore.for(key) : {}
          end

          def quiet_premise(lane, item, phase, lore)
            snap = item.effective_snapshot.to_h
            title = snap["title"].presence || item.name.presence || "the song"
            handwritten = Triptych::Radio::SongLore.prompt_lines(lore).join(" ")
            text = [
              "In the #{phase.humanize} of #{lane.name}, stage a compressed zero-parody The Quiet Between Us segment leading into \"#{title}\".",
              handwritten,
              "Use psychological realism, concrete sensory detail, unfinished sentences, and subtextual restraint.",
              "Cold-open on the physical anchor, let the memory diverge or deepen, approach the unspoken truth without explaining the song directly, then hand cleanly back to the music."
            ].compact.join(" ")

            {
              text: text,
              source: "quiet_between_us_lore",
              lore: lore
            }
          end

          def semantic_themes(item)
            semantic = item.live_profile&.semantic_data.to_h
            values = semantic["themes"] || semantic["lyrical_themes"] || semantic["subjects"] || semantic.dig("analysis", "themes")
            Array(values).map(&:to_s).reject(&:blank?).first(4)
          rescue StandardError
            []
          end
        end
      end
    end
  end
end
