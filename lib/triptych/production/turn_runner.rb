# frozen_string_literal: true

require "json"

module Triptych
  module Production
    # Side-by-side Co-Pilot execution loop (TAP-022):
    #   1. Snapshot REAPER & compute ProjectDiffer delta since last turn
    #   2. Wrap agent mutations in REAPER Undo_BeginBlock / Undo_EndBlock
    #   3. Run up to MAX_ITERATIONS tool-calling turns across Production::Tools
    #      and Scythe::Tools::Registry, streaming progress over ProductionChannel
    #   4. Re-snapshot REAPER into session.last_reaper_snapshot
    class TurnRunner
      MAX_ITERATIONS = 10

      SYSTEM_PROMPT = <<~SYS.freeze
        You are the Triptych Production Co-Pilot working side-by-side with a music producer inside a live REAPER session.
        You have direct access to:
        - Ear-tuned presets (`preset_capture_from_track`, `preset_list`, `preset_inspect`, `preset_apply_to_track`)
        - Take scaffolding & section-aware MIDI (`scaffold_take_to_reaper`, `midi_generate_section`, `midi_capture_pattern`)
        - Scythe DAW tools (`dsl_list_tracks`, `dsl_track_volume`, `dsl_track_pan`, `dsl_track_mute`, `dsl_track_solo`, `dsl_set_fx_param`, `dsl_bypass_fx`, `dsl_set_tempo`, `midi_insert_notes`, `midi_generate_chord`, `midi_generate_arpeggio`, `midi_generate_euclidean`, etc.)

        Rules:
        1. Always respect `[Since last turn, user modified in REAPER: ...]` — those are manual ear-tuned edits the producer just made. Never overwrite them unless explicitly asked.
        2. Before mutating a track by name, call `dsl_list_tracks` if track indices aren't already in the snapshot.
        3. Keep explanations concise, musical, and grounded in exact tool results.
      SYS

      def initialize(session:, bridge: nil, client: nil, broadcaster: nil)
        @session = session
        @bridge = bridge
        @client = client
        @broadcaster = broadcaster
      end

      def run!(user_prompt, assistant_turn: nil, controls: {})
        started_at = Process.clock_gettime(Process::CLOCK_MONOTONIC)
        bridge = resolve_bridge

        user_turn = Turn.create!(
          parent_id: @session.id,
          group_id: @session.id,
          seq: @session.next_turn_seq,
          frmt: "user",
          status: "succeeded",
          content: user_prompt.to_s
        )

        before_snap = ProjectDiffer.snapshot(bridge)
        diff = ProjectDiffer.diff(@session.last_reaper_snapshot, before_snap)

        assistant_turn ||= Turn.create!(
          parent_id: @session.id,
          group_id: @session.id,
          seq: @session.next_turn_seq,
          frmt: "assistant",
          status: "running",
          content: "",
          reaper_diff_before: diff
        )

        undo_label = "Triptych Turn ##{assistant_turn.seq}"
        assistant_turn.update!(
          status: "running",
          reaper_diff_before: diff,
          undo_label: undo_label
        )
        broadcast("turn_started", turn_id: assistant_turn.id, diff: diff, snapshot: before_snap)

        sys_prompt = build_system_prompt(before_snap, diff, controls)
        chat = Triptych::LLM.chat(
          model: @session.model_slug.presence || :assistant,
          preset: :assistant,
          client: @client
        )
        chat.with_instructions(sys_prompt)

        # Replay recent history (last 8 turns) for conversational continuity
        @session.turns.where.not(id: [user_turn.id, assistant_turn.id]).to_a.last(8).each do |t|
          next if t.content.blank?
          next unless %w[user assistant].include?(t.role)

          chat.push(role: t.role, content: t.content)
        end

        diff_note = ProjectDiffer.format_context_note(diff)
        full_user_msg = diff_note ? "#{diff_note}\n\n#{user_prompt}" : user_prompt.to_s

        schemas = available_tool_schemas
        recorded_calls = []
        undo_opened = begin_undo_block(bridge)

        response = chat.ask(full_user_msg, tools: schemas)
        iterations = 0

        while response.tool_calls.any? && iterations < MAX_ITERATIONS
          iterations += 1
          chat.push(response.raw_message)

          response.tool_calls.each do |tc|
            t0 = Process.clock_gettime(Process::CLOCK_MONOTONIC)
            broadcast("tool_call", turn_id: assistant_turn.id, name: tc[:name], arguments: tc[:arguments])

            result = execute_tool(tc[:name], tc[:arguments], bridge: bridge)
            ms = ((Process.clock_gettime(Process::CLOCK_MONOTONIC) - t0) * 1000).round(1)

            entry = {
              "id" => tc[:id] || "call_#{iterations}_#{recorded_calls.size}",
              "name" => tc[:name],
              "arguments" => tc[:arguments],
              "result" => result,
              "duration_ms" => ms,
              "undo_label" => undo_label
            }
            recorded_calls << entry
            assistant_turn.update!(tool_calls: recorded_calls)
            broadcast("tool_result", turn_id: assistant_turn.id, tool_call: entry)

            chat.push(
              role: "tool",
              tool_call_id: entry["id"],
              content: safe_json(result)
            )
          end

          response = chat.continue(tools: schemas)
        end

        end_undo_block(bridge, undo_label) if undo_opened
        after_snap = ProjectDiffer.snapshot(bridge)
        @session.update!(last_reaper_snapshot: after_snap)

        elapsed_ms = ((Process.clock_gettime(Process::CLOCK_MONOTONIC) - started_at) * 1000).round(1)
        assistant_turn.update!(
          status: "succeeded",
          content: response.content.to_s,
          tool_calls: recorded_calls,
          model_slug: chat.model,
          duration_ms: elapsed_ms
        )
        broadcast("turn_completed", turn_id: assistant_turn.id, content: assistant_turn.content, tool_calls: recorded_calls, snapshot: after_snap)
        assistant_turn
      rescue StandardError => e
        end_undo_block(bridge, "Triptych Turn (aborted)") if defined?(undo_opened) && undo_opened
        if assistant_turn
          assistant_turn.update!(status: "failed", error_message: "#{e.class}: #{e.message}", content: assistant_turn.content.presence || "Turn failed: #{e.message}")
          broadcast("turn_failed", turn_id: assistant_turn.id, error: e.message)
        end
        raise
      end

      private

      def resolve_bridge
        return @bridge if @bridge
        return Triptych::Adapters::Daw.bridge(instance: @session.scythe_instance.to_sym) if Triptych::Adapters::Daw.scythe_available?

        nil
      rescue StandardError
        nil
      end

      def build_system_prompt(snapshot, diff, controls)
        parts = [SYSTEM_PROMPT]

        if @session.work
          parts << "Bound Work: #{@session.work.title} (slug: #{@session.work.slug})"
        end
        if @session.take
          tk = @session.take
          parts << "Bound Take ##{tk.id}: kind=#{tk.kind}, bpm=#{tk.bpm || 'unknown'}, time_sig=#{tk.try(:time_signature) || '4/4'}"
        end

        if snapshot["online"]
          track_lines = Array(snapshot["tracks"]).map do |t|
            fx = Array(t["fx_names"]).any? ? " [FX: #{t['fx_names'].join(', ')}]" : ""
            "  #{t['index']}: #{t['name']} (vol=#{ProjectDiffer.to_db(t['vol'])}, mute=#{t['mute']}, solo=#{t['solo']})#{fx}"
          end.join("\n")
          parts << "Current REAPER State (project=#{snapshot['project_name']}, tempo=#{snapshot['tempo'] || '?'} BPM):\n#{track_lines}"
        else
          parts << "REAPER Bridge Status: offline (#{snapshot['error'] || 'no connection'}). You can still list/inspect saved presets and explain next steps."
        end

        merged_controls = (@session.active_controls || {}).merge((controls || {}).transform_keys(&:to_s))
        if merged_controls.any?
          parts << Prompts.builder.prompt("").with_controls(merged_controls).build
        end

        parts.join("\n\n")
      end

      def available_tool_schemas
        schemas = Tools.openai_schemas.dup
        if Triptych::Adapters::Daw.scythe_available?
          profile = (@session.tool_profile.presence || "dsl_production").to_sym
          schemas.concat(Triptych::Adapters::Daw.tool_schemas(profile: profile))
        end
        schemas
      rescue StandardError
        Tools.openai_schemas
      end

      def execute_tool(name, arguments, bridge:)
        if Tools.handles?(name)
          Tools.call(name, arguments, bridge: bridge, session: @session)
        elsif Triptych::Adapters::Daw.scythe_available?
          Triptych::Adapters::Daw.call_tool(
            name,
            arguments,
            instance: @session.scythe_instance.to_sym,
            session_key: "trip_prod_#{@session.id}"
          )
        else
          { ok: false, error: "Tool #{name} unavailable (Scythe not loaded)" }
        end
      rescue StandardError => e
        { ok: false, error: "#{e.class}: #{e.message}" }
      end

      def begin_undo_block(bridge)
        return false unless bridge

        bridge.call("Undo_BeginBlock")
        true
      rescue StandardError
        false
      end

      def end_undo_block(bridge, label)
        return unless bridge

        bridge.call("Undo_EndBlock", label.to_s, -1)
      rescue StandardError
        nil
      end

      def broadcast(event, payload = {})
        data = { event: event, session_id: @session.id }.merge(payload)
        @broadcaster&.call(data)
        if defined?(Triptych::ProductionChannel)
          Triptych::ProductionChannel.broadcast_to(@session, data)
        end
      rescue StandardError
        nil
      end

      def safe_json(obj)
        JSON.generate(obj)
      rescue StandardError
        obj.to_s
      end
    end
  end
end
