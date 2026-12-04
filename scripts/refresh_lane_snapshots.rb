# bin/rails runner scripts/refresh_lane_snapshots.rb — run AFTER batch completes
Triptych::Playlists::Item.active.find_each do |item|
  fn = File.basename(item.file_path.to_s)
  cand = AudioProfiler::AudioProfile.where("file_path LIKE ?", "%/audio/catalog/%")
                                    .select { |p| File.basename(p.file_path) == fn }
  next unless (p = cand.first)
  sem = p.semantic_data.to_h; ac = p.acoustic_data.to_h
  item.update!(snapshot: item.snapshot.merge(
    "genres" => sem["primary_genres"], "moods" => sem["moods"],
    "vocal_gender" => sem.dig("vocal_profile", "gender"),
    "bpm" => ac.dig("rhythm", "bpm") || ac["bpm"], "key" => ac["key"]
  ).compact)
  print "."
end
puts " refreshed"