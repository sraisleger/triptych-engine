# frozen_string_literal: true

module Triptych
  module Production
    # Distills a completed side-by-side `Production::Session` into a clean,
    # replayable `Vybz::Recipe` (TAP-031) by inspecting applied presets and the
    # final REAPER track/FX state.
    class RecipeExtractor
      def extract(session, slug: nil, description: nil)
        require "vybz/recipe"
        snap = session.last_reaper_snapshot || {}
        tracks = Array(snap["tracks"])
        base_slug = (slug.presence || session.name.to_s.downcase.gsub(/[^a-z0-9]+/, "-").gsub(/\A-|-\z/, ""))
        base_slug = "workflow-#{SecureRandom.hex(3)}" if base_slug.empty?

        steps = [
          {
            "op" => "project_init",
            "bpm" => "{{take.bpm}}",
            "time_signature" => snap["time_sig"].presence || "4/4",
            "markers_from" => "take_sections"
          },
          {
            "op" => "import_stems",
            "role_map" => { "vocal" => "vocals", "drums" => "drums", "bass" => "bass", "backing" => "backing" }
          },
          {
            "op" => "gain_stage_lufs",
            "targets" => { "vocals" => -18.0, "drums" => -16.0, "bass" => -18.0, "backing" => -20.0 }
          }
        ]

        # Collect presets actually applied during the session's turns
        applied_presets = []
        session.turns.each do |t|
          Array(t.tool_calls).each do |tc|
            next unless tc["name"] == "preset_apply_to_track"

            args = tc["arguments"] || {}
            applied_presets << {
              "op" => "apply_preset",
              "preset" => args["preset_ref"].to_s,
              "track_role" => args["track_ref"].to_s,
              "mode" => (args["mode"] || "replace").to_s
            }
          end
        end

        # Deduplicate to final preset per target track
        by_track = {}
        applied_presets.each { |p| by_track[p["track_role"].downcase] = p }
        steps.concat(by_track.values)

        steps << {
          "op" => "save_rpp",
          "path" => "storage/productions/#{base_slug}/{{work.slug}}_{{take.id}}.RPP"
        }
        steps << {
          "op" => "render_master",
          "format" => "flac",
          "qc" => { "target_lufs" => -14.0, "tolerance_lu" => 1.5 }
        }

        roles = tracks.map { |t| t["name"].to_s.downcase }.uniq.first(6)
        ::Vybz::Recipe.new(
          slug: base_slug,
          description: description.presence || "Distilled from Co-Pilot session '#{session.name}'",
          requires_roles: roles,
          steps: steps,
          metadata: { "source_session_id" => session.id }
        )
      end
    end
  end
end
