# frozen_string_literal: true

module Triptych
  module Divination
    # Materializes a resolver/dealer trackset into the same Lane/Item storage
    # used by the arranger and wireless. Provenance lives on lane data; item
    # snapshots preserve the catalog facts used at generation time.
    class PlaylistLane
      def call(name:, provenance:, tracks:)
        lane = Triptych::Playlists::Lane.create!(
          name: name,
          data: provenance.stringify_keys
        )

        Array(tracks).each do |track|
          profile = track[:profile]
          next unless profile

          lane.add_item!(
            file_path: track[:file_path] || profile.file_path,
            audio_profile_id: profile.id,
            snapshot: track[:snapshot] || snapshot_for(profile, track)
          )
        end

        lane
      end

      private

      def snapshot_for(profile, track)
        acoustic = profile.acoustic_data.to_h
        semantic = profile.semantic_data.to_h
        {
          "title" => track[:title] || profile.title || File.basename(profile.file_path.to_s, ".*"),
          "duration_sec" => track[:duration] || acoustic["duration_sec"],
          "bpm" => track[:bpm] || acoustic["bpm"],
          "key" => track[:key] || acoustic["key"],
          "energy" => track[:energy] || acoustic["energy"],
          "genres" => Array(semantic["primary_genres"]).first(3),
          "moods" => Array(semantic["moods"]).first(4),
          "vocal_gender" => semantic.dig("vocal_profile", "gender"),
          "divination_score" => track[:score],
          "divination_reason" => track[:reason],
          "matched_terms" => Array(track[:matched_terms])
        }
      end
    end
  end
end
