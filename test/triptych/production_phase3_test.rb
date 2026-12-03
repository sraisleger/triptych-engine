# frozen_string_literal: true

$LOAD_PATH.unshift File.expand_path("../../lib", __dir__)
$LOAD_PATH.unshift File.expand_path("../../../../vendor/vybz/lib", __dir__)

require "minitest/autorun"
require "active_support/all"
require "triptych"
require "ostruct"
require "tmpdir"

Triptych::SchemaBridge.boot_in_memory_sqlite!

class ProductionPhase3Test < Minitest::Test
  class FakeBridge
    attr_reader :calls, :tracks

    def initialize
      @calls = []
      @tracks = [
        { "index" => 0, "name" => "Vocals", "vol" => 1.0, "pan" => 0.0, "mute" => false, "solo" => false, "fx_names" => ["VST: ReaComp"] }
      ]
    end

    def call(fn, *args)
      @calls << [fn.to_s, *args]
      case fn.to_s
      when "GetAllTracksInfo" then { "tracks" => @tracks }
      when "CountTracks" then @tracks.size
      when "InsertTrackAtIndex"
        idx = args[0].to_i
        @tracks.insert(idx, { "index" => idx, "name" => "Track #{idx + 1}", "vol" => 1.0, "pan" => 0.0, "mute" => false, "solo" => false, "fx_names" => [] })
        true
      when "GetSetMediaTrackInfo_String"
        t = @tracks[args[0].to_i]
        t["name"] = args[3].to_s if t && args[1] == "P_NAME" && args[2]
        t ? t["name"] : ""
      when "TrackFX_GetCount" then 1
      when "TrackFX_GetFXName" then "VST: ReaComp"
      when "TrackFX_GetPreset" then "Vocal Glue"
      when "TrackFX_GetEnabled" then true
      when "TrackFX_GetNumParams" then 1
      when "TrackFX_GetParamName" then "Thresh"
      when "TrackFX_GetParamNormalized" then 0.45
      when "TrackFX_GetFormattedParamValue" then "-18.0 dB"
      when "GetTrackStateChunk" then "<TRACK\n  <FXCHAIN\n    <VST \"VST: ReaComp\" reacomp.dll>\n    >\n  >\n>"
      when "TakeLoudness" then { "lufs_integrated" => -22.0 }
      when "CreateTrackSend" then 0
      else true
      end
    end

    def call_batch(calls)
      calls.map { |c| { ok: true, ret: call(c[:fn] || c["fn"], *Array(c[:args] || c["args"])) } }
    end
  end

  def setup
    Obj.delete_all
    Conx.delete_all
  end

  def test_recipe_extractor_governance_and_runner
    bridge = FakeBridge.new
    Triptych::Production::StudioPreset.capture_from_track!(bridge, "Vocals", name: "night-vocal-v1", target_role: "vocals", sync_yaml: false)

    session = Triptych::Production::Session.create!(name: "Night Session")
    session.update!(last_reaper_snapshot: Triptych::Production::ProjectDiffer.snapshot(bridge))
    Triptych::Production::Turn.create!(
      parent_id: session.id,
      group_id: session.id,
      seq: 0,
      frmt: "assistant",
      tool_calls: [{ "name" => "preset_apply_to_track", "arguments" => { "preset_ref" => "night-vocal-v1", "track_ref" => "Vocals", "mode" => "replace" } }]
    )

    recipe = Triptych::Production::RecipeExtractor.new.extract(session, slug: "night-wf-v1")
    assert recipe.valid?
    assert_includes recipe.steps.map { |s| s["op"] }, "apply_preset"

    wf = Triptych::Production::Workflow.create_from_recipe!(recipe, source_session_id: session.id, sync_yaml: false)
    assert_equal "untested", wf.canary_status
    refute wf.canary_approved?

    # Canary Gate blocks batch before approval
    assert_raises(Triptych::Production::Governance::GuardrailError) do
      Triptych::Production::Governance.check_canary_gate!(wf)
    end

    # Approve canary & verify batch gate opens
    wf.approve_canary!(take_id: 99)
    assert wf.canary_approved?
    assert Triptych::Production::Governance.check_canary_gate!(wf)

    # Run RecipeRunner inside a temp dir so save_rpp / render_master don't pollute repo
    Dir.mktmpdir do |dir|
      Dir.chdir(dir) do
        sec_list = [OpenStruct.new(label: "Intro", start_time: 0.0)]
        sections_rel = sec_list.dup
        sections_rel.define_singleton_method(:order) { |*_args| sec_list }
        take = OpenStruct.new(
          id: 99,
          bpm: 124.0,
          time_signature: "4/4",
          work: OpenStruct.new(slug: "static-rain"),
          sections: sections_rel,
          stems: [OpenStruct.new(role: "vocals", file_path: "/tmp/vox.wav")]
        )

        res = Triptych::Production::RecipeRunner.new(bridge: bridge, workflow_slug: wf.slug).run!(recipe, take: take)
        assert res[:ok], "Expected RecipeRunner ok, got: #{res.inspect}"
        assert_equal "storage/productions/night-wf-v1/static-rain_99.RPP", res[:rpp_path]
        assert_includes bridge.calls.map(&:first), "SetMediaItemInfo_Value" # LUFS gain staging
        assert_includes bridge.calls.map(&:first), "Main_SaveProjectEx"

        # Verify mtime overwrite guardrail
        FileUtils.touch(res[:rpp_path])
        past = Time.now - 3600
        blocked = Triptych::Production::RecipeRunner.new(bridge: bridge, workflow_slug: wf.slug).run!(recipe, take: take, last_run_at: past)
        refute blocked[:ok]
        assert_equal "governance", blocked[:failed_step]
      end
    end
  end
end
