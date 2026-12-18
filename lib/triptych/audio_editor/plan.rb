# frozen_string_literal: true

module Triptych
  module AudioEditor
    # Turns editor objects into render "outputs": plain hashes the Renderer
    # can execute without touching the database again.
    #   cut     → one output, one item
    #   stitch  → one output, N items
    #   split   → N outputs, one item each
    module Plan
      module_function

      def item_for(clip, overrides = {})
        o = overrides.to_h.stringify_keys
        {
          "source_id" => clip.parent_id, "in" => clip.in_sec.to_f, "out" => clip.out_sec.to_f,
          "gain_db" => o["gain_db"].to_f, "fade_in" => o["fade_in"].to_f, "fade_out" => o["fade_out"].to_f,
          "label" => clip.name
        }
      end

      def from_sequence(sequence)
        clips = Triptych::AudioEditor::Clip.active.where(id: sequence.items.map { |i| i["clip_id"] }).index_by(&:id)
        items = sequence.items.filter_map { |i| (c = clips[i["clip_id"]]) && item_for(c, i) }
        raise ArgumentError, "sequence has no playable clips" if items.empty?

        [{ "name" => sequence.name, "items" => items, "crossfade" => sequence.crossfade_sec.to_f }]
      end

      def from_clips(clips, stitch: false, name: nil)
        clips = Array(clips)
        raise ArgumentError, "no clips selected" if clips.empty?

        if stitch
          [{ "name" => name.presence || "stitch", "items" => clips.map { |c| item_for(c) }, "crossfade" => 0.0 }]
        else
          clips.map { |c| { "name" => c.name, "items" => [item_for(c)], "crossfade" => 0.0 } }
        end
      end
    end
  end
end
