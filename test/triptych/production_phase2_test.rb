# frozen_string_literal: true

$LOAD_PATH.unshift File.expand_path("../../lib", __dir__)
$LOAD_PATH.unshift File.expand_path("../../../../vendor/vybz/lib", __dir__)

require "minitest/autorun"
require "active_support/all"
require "triptych"
require "ostruct"
require "tmpdir"

Triptych::SchemaBridge.boot_in_memory_sqlite!

class ProductionPhase2Test < Minitest::Test
  class FakeBridge
    attr_reader :calls, :tracks, :tempo

    def initialize(tracks: nil, tempo: 120.0)
      @calls = []
      @tempo = tempo
      @tracks = tracks || [
        { "index" => 0, "name" => "Lead Vocal", "vol" => 1.0, "pan" => 0.0, "mute" => false, "solo" => false, "fx_names" => ["VST: ReaComp"] },
        { "index" => 1, "name" => "Backing Vocals", "vol" => 0.8, "pan" => 0.1, "mute" => false, "solo" => false, "fx_names" => [] }
      ]
      @notes = [{ "pitch" => 60, "start" => 0.0, "length" => 0.5, "velocity" => 100 }]
    end

    def call(fn, *args)
      @calls << [fn.to_s, *args]
      case fn.to_s
      when "GetAllTracksInfo" then { "tracks" => @tracks }
      when "Master_GetTempo" then @tempo
      when "GetProjectName" then "NightStatic.RPP"
      when "TimeMap_GetTimeSigAtTime" then { "num" => 4, "den" => 4 }
      when "CountTracks" then @tracks.size
      when "InsertTrackAtIndex"
        idx = args[0].to_i
        @tracks.insert(idx, { "index" => idx, "name" => "Track #{idx + 1}", "vol" => 1.0, "pan" => 0.0, "mute" => false, "solo" => false, "fx_names" => [] })
        true
      when "GetSetMediaTrackInfo_String"
        t = @tracks[args[0].to_i]
        t["name"] = args[3].to_s if t && args[1] == "P_NAME" && args[2]
        t ? t["name"] : ""
      when "TrackFX_GetCount" then (@tracks[args[0].to_i]&.dig("fx_names") || []).size
      when "TrackFX_GetFXName" then @tracks[args[0].to_i]&.dig("fx_names", args[1].to_i) || "VST: ReaComp"
      when "TrackFX_GetPreset" then "Vocal Glue"
      when "TrackFX_GetEnabled" then true
      when "TrackFX_GetNumParams" then 2
      when "TrackFX_GetParamName" then args[2].to_i.zero? ? "Thresh" : "Wet"
      when "TrackFX_GetParamNormalized" then args[2].to_i.zero? ? 0.42 : 0.85
      when "TrackFX_GetFormattedParamValue" then args[2].to_i.zero? ? "-18.4 dB" : "85%"
      when "GetTrackStateChunk" then "<TRACK\n  <FXCHAIN\n    <VST \"VST: ReaComp\" reacomp.dll>\n    >\n  >\n>"
      when "TrackFX_AddByName" then 0
      when "CreateMIDIItem" then { "item_index" => 0 }
      when "MIDI_CountEvts" then @notes.size
      when "MIDI_GetNote" then @notes[args[2].to_i]
      when "SetTempo"
        @tempo = args[0].to_f
        true
      else true
      end
    end

    def call_batch(batch)
      batch.map do |c|
        fn = c[:fn] || c["fn"]
        args = Array(c[:args] || c["args"])
        { ok: true, ret: call(fn, *args) }
      end
    end
  end

  def setup
    Obj.delete_all
    Conx.delete_all
  end

  def test_studio_preset_capture_yaml_and_apply
    bridge = FakeBridge.new
    Dir.mktmpdir do |dir|
      preset = Triptych::Production::StudioPreset.capture_from_track!(
        bridge,
        "Lead Vocal",
        name: "Night Vocal",
        target_role: "vocals",
        sync_yaml: false
      )
      path = preset.sync_yaml!(dir: dir)
      assert File.exist?(path)
      assert_equal ["VST: ReaComp"], preset.plugin_names

      res = preset.apply_to_track!(bridge, "Backing Vocals", mode: :replace, param_overrides: { "Wet" => 0.45 })
      assert_equal :fxchain_chunk, res[:applied_via]
      assert_equal 1, res[:overrides_applied]
      assert_includes bridge.calls.map(&:first), "SetTrackStateChunk"
    end
  end

  def test_project_differ_detects_human_reaper_edits
    bridge = FakeBridge.new
    snap1 = Triptych::Production::ProjectDiffer.snapshot(bridge)

    bridge.tracks[0]["vol"] = 0.5
    bridge.tracks[0]["mute"] = true
    bridge.tracks[1]["fx_names"] << "VST: ReaEQ"
    bridge.call("SetTempo", 126.0)

    snap2 = Triptych::Production::ProjectDiffer.snapshot(bridge)
    diff = Triptych::Production::ProjectDiffer.diff(snap1, snap2)

    assert diff["changed"]
    note = Triptych::Production::ProjectDiffer.format_context_note(diff)
    assert_includes note, "Tempo: 120.0 → 126.0 BPM"
    assert_includes note, "Lead Vocal: Vol"
    assert_includes note, "Muted"
    assert_includes note, "FX +[VST: ReaEQ]"
  end

  def test_turn_runner_executes_tool_loop_with_undo_block_and_diff
    bridge = FakeBridge.new
    session = Triptych::Production::Session.create!(name: "Test Co-Pilot")
    session.update!(last_reaper_snapshot: Triptych::Production::ProjectDiffer.snapshot(bridge))

    # Simulate human tweaking tempo before sending turn
    bridge.call("SetTempo", 124.0)

    seen_prompts = []
    step = 0
    fake_client = Object.new
    fake_client.define_singleton_method(:call) do |messages:, **_opts|
      step += 1
      seen_prompts << messages
      if step == 1
        {
          "choices" => [{
            "message" => {
              "role" => "assistant",
              "content" => "",
              "tool_calls" => [{
                "id" => "tc_1",
                "type" => "function",
                "function" => {
                  "name" => "preset_capture_from_track",
                  "arguments" => { "track_ref" => "Lead Vocal", "name" => "Vocal Copy", "target_role" => "vocals" }.to_json
                }
              }]
            }
          }]
        }
      else
        {
          "choices" => [{
            "message" => {
              "role" => "assistant",
              "content" => "Captured Vocal Copy preset and noticed your 124 BPM change."
            }
          }]
        }
      end
    end

    turn = Triptych::Production::TurnRunner.new(session: session, bridge: bridge, client: fake_client).run!("Capture Lead Vocal FX")
    assert_equal "succeeded", turn.status
    assert_equal 1, turn.tool_calls.size
    assert_equal "preset_capture_from_track", turn.tool_calls.first["name"]
    assert_includes bridge.calls.map(&:first), "Undo_BeginBlock"
    assert_includes bridge.calls.map(&:first), "Undo_EndBlock"
    assert_includes turn.reaper_diff_before["summary_lines"].join, "120.0 → 124.0 BPM"
    user_msg = seen_prompts.first.find { |m| m[:role] == "user" }
    assert_includes user_msg[:content], "120.0 → 124.0 BPM"
  end

  def test_project_scaffolder_and_midi_section_writer
    bridge = FakeBridge.new
    sec_list = [
      OpenStruct.new(label: "Intro", start_time: 0.0, end_time: 16.0),
      OpenStruct.new(label: "Chorus", start_time: 16.0, end_time: 32.0)
    ]
    sections_rel = sec_list.dup
    sections_rel.define_singleton_method(:order) { |*_args| sec_list }

    take = OpenStruct.new(
      id: 42,
      bpm: 128.0,
      time_signature: "4/4",
      sections: sections_rel,
      stems: [OpenStruct.new(role: "drums", file_path: "/tmp/drums.wav")],
      master_path: nil
    )

    res = Triptych::Production::ProjectScaffolder.new(bridge: bridge).scaffold_take!(take)
    assert res[:ok]
    assert_equal 2, res[:markers_created]
    assert_equal ["Drums"], res[:tracks_created]
    assert_includes bridge.calls, ["InsertMediaOnTrack", 2, "/tmp/drums.wav", 0.0]

    writer = Triptych::Production::MidiSectionWriter.new(bridge: bridge, take: take)
    midi_res = writer.generate!(track_ref: "Lead Vocal", kind: "arpeggio", section_name: "Chorus", bars: 2, root: "A", scale: "minor")
    assert midi_res[:ok]
    assert_equal 16, midi_res[:notes_inserted]
    assert_equal 16.0, midi_res[:start_sec]

    pat = writer.capture_pattern("Lead Vocal", item_index: 0)
    assert pat[:ok]
    assert_equal 1, pat[:note_count]
  end
end
