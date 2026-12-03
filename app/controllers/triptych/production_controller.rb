# frozen_string_literal: true

module Triptych
  class ProductionController < ApplicationController
    skip_forgery_protection if: -> { request.format.json? || request.content_type&.include?("application/json") }

    def index
      @sessions = Production::Session.active.order(updated_at: :desc).to_a
      @session = if params[:id].present?
                   Production::Session.active.find_by(id: params[:id])
                 else
                   @sessions.first
                 end

      if @session.nil? && obj_ready?
        default_work = load_works.first
        default_take = default_work&.takes&.first
        @session = Production::Session.create!(
          name: default_work ? "#{default_work.title} — Co-Pilot" : "Default Co-Pilot Session",
          owner_id: default_work&.id&.to_s,
          loc_id: default_take&.id&.to_s,
          tool_profile: "dsl_production"
        )
        @sessions = [@session]
      end

      render_workspace(@session)
    end

    def show
      @session = Production::Session.active.find(params[:id])
      @sessions = Production::Session.active.order(updated_at: :desc).to_a

      respond_to do |format|
        format.json { render json: serialize_session(@session) }
        format.html { render_workspace(@session) }
      end
    end

    def create_session
      work_id = params[:work_id].presence
      take_id = params[:take_id].presence
      work = work_id && defined?(Triptych::Work) ? Triptych::Work.find_by(id: work_id) : nil
      title = params[:name].presence || (work ? "#{work.title} — Co-Pilot" : "Co-Pilot Session #{Time.now.strftime('%H:%M')}")

      sess = Production::Session.create!(
        name: title,
        owner_id: work_id&.to_s,
        loc_id: take_id&.to_s,
        scythe_instance: params[:scythe_instance].presence || "default",
        tool_profile: params[:tool_profile].presence || "dsl_production",
        model_slug: params[:model_slug].presence
      )

      respond_to do |format|
        format.json { render json: serialize_session(sess), status: :created }
        format.html { redirect_to "/trip/production/#{sess.id}" }
      end
    end

    def sync_reaper
      sess = Production::Session.active.find(params[:id])
      bridge = resolve_bridge(sess)
      curr_snap = Production::ProjectDiffer.snapshot(bridge)
      diff = Production::ProjectDiffer.diff(sess.last_reaper_snapshot, curr_snap)

      if ActiveModel::Type::Boolean.new.cast(params[:commit]) || sess.last_reaper_snapshot.blank?
        sess.update!(last_reaper_snapshot: curr_snap) if curr_snap["online"]
      end

      render json: {
        ok: true,
        online: curr_snap["online"],
        snapshot: curr_snap,
        diff: diff
      }
    end

    def create_turn
      sess = Production::Session.active.find(params[:id])
      prompt = params[:prompt].to_s.strip
      return render json: { ok: false, error: "Prompt cannot be empty" }, status: :unprocessable_entity if prompt.empty?

      controls = permit_hash(params[:controls])
      updates = {}
      updates[:active_controls] = controls if controls.any?
      updates[:model_slug] = params[:model_slug].to_s if params[:model_slug].present?
      sess.update!(updates) if updates.any?

      run_sync = ActiveModel::Type::Boolean.new.cast(params[:sync])
      if run_sync
        turn = Production::TurnRunner.new(session: sess).run!(prompt, controls: controls)
        render json: { ok: true, async: false, turn: serialize_turn(turn), snapshot: sess.reload.last_reaper_snapshot }
      else
        assistant_turn = Production::Turn.create!(
          parent_id: sess.id,
          group_id: sess.id,
          seq: sess.next_turn_seq + 1,
          frmt: "assistant",
          status: "queued",
          content: ""
        )
        Triptych::ProductionTurnJob.perform_later(
          session_id: sess.id,
          turn_id: assistant_turn.id,
          prompt: prompt,
          controls: controls
        )
        render json: { ok: true, async: true, turn: serialize_turn(assistant_turn) }, status: :accepted
      end
    rescue StandardError => e
      render json: { ok: false, error: e.message }, status: :unprocessable_entity
    end

    def show_turn
      sess = Production::Session.active.find(params[:id])
      turn = sess.turns.find(params[:turn_id])
      render json: {
        ok: true,
        turn: serialize_turn(turn),
        snapshot: sess.last_reaper_snapshot
      }
    end

    def capture_preset
      sess = Production::Session.active.find(params[:id])
      bridge = resolve_bridge(sess)
      raise Triptych::Error, "REAPER bridge unavailable" unless bridge

      preset = Production::StudioPreset.capture_from_track!(
        bridge,
        params[:track_ref].presence || 0,
        name: params[:name].presence,
        kind: (params[:kind].presence || "fx_chain").to_sym,
        target_role: params[:target_role].presence || "general",
        source_work_id: sess.work_id,
        notes: params[:notes].presence
      )
      render json: { ok: true, preset: serialize_preset(preset) }, status: :created
    rescue StandardError => e
      render json: { ok: false, error: e.message }, status: :unprocessable_entity
    end

    def apply_preset
      sess = Production::Session.active.find(params[:id])
      bridge = resolve_bridge(sess)
      raise Triptych::Error, "REAPER bridge unavailable" unless bridge

      preset = Production::StudioPreset.find_by_slug_or_id(params[:preset_ref])
      raise Triptych::Error, "Preset not found" unless preset

      overrides = permit_hash(params[:param_overrides]).transform_values(&:to_f)
      res = preset.apply_to_track!(
        bridge,
        params[:track_ref].presence || 0,
        mode: (params[:mode].presence || "replace").to_sym,
        param_overrides: overrides
      )
      curr_snap = Production::ProjectDiffer.snapshot(bridge)
      sess.update!(last_reaper_snapshot: curr_snap) if curr_snap["online"]

      render json: { ok: true, result: res, snapshot: curr_snap }
    rescue StandardError => e
      render json: { ok: false, error: e.message }, status: :unprocessable_entity
    end

    def scaffold_take
      sess = Production::Session.active.find(params[:id])
      bridge = resolve_bridge(sess)
      raise Triptych::Error, "REAPER bridge unavailable" unless bridge

      take = params[:take_id].present? ? Triptych::Take.find_by(id: params[:take_id]) : sess.take
      raise Triptych::Error, "No Take bound to this session" unless take

      res = Production::ProjectScaffolder.new(bridge: bridge).scaffold_take!(take)
      curr_snap = Production::ProjectDiffer.snapshot(bridge)
      sess.update!(last_reaper_snapshot: curr_snap) if curr_snap["online"]

      render json: { ok: true, result: res, snapshot: curr_snap }
    rescue StandardError => e
      render json: { ok: false, error: e.message }, status: :unprocessable_entity
    end

    def generate_midi
      sess = Production::Session.active.find(params[:id])
      bridge = resolve_bridge(sess)
      raise Triptych::Error, "REAPER bridge unavailable" unless bridge

      writer = Production::MidiSectionWriter.new(bridge: bridge, take: sess.take)
      res = if params[:action_kind].to_s == "capture"
              writer.capture_pattern(params[:track_ref].presence || 0, item_index: (params[:item_index] || 0).to_i)
            else
              writer.generate!(permit_hash(params.slice(:track_ref, :kind, :section_name, :start_bar, :bars, :root, :scale, :hits, :steps)))
            end

      curr_snap = Production::ProjectDiffer.snapshot(bridge)
      sess.update!(last_reaper_snapshot: curr_snap) if curr_snap["online"]

      render json: { ok: true, result: res, snapshot: curr_snap }
    rescue StandardError => e
      render json: { ok: false, error: e.message }, status: :unprocessable_entity
    end

    def undo_reaper
      sess = Production::Session.active.find(params[:id])
      bridge = resolve_bridge(sess)
      raise Triptych::Error, "REAPER bridge unavailable" unless bridge

      bridge.call("Main_OnCommand", 40029, 0) # Edit: Undo
      curr_snap = Production::ProjectDiffer.snapshot(bridge)
      sess.update!(last_reaper_snapshot: curr_snap) if curr_snap["online"]

      render json: { ok: true, snapshot: curr_snap }
    rescue StandardError => e
      render json: { ok: false, error: e.message }, status: :unprocessable_entity
    end

    def distill_workflow
      sess = Production::Session.active.find(params[:id])
      recipe = Production::RecipeExtractor.new.extract(
        sess,
        slug: params[:slug].presence,
        description: params[:description].presence
      )
      wf = Production::Workflow.create_from_recipe!(recipe, source_session_id: sess.id)
      render json: { ok: true, workflow: serialize_workflow(wf) }, status: :created
    rescue StandardError => e
      render json: { ok: false, error: e.message }, status: :unprocessable_entity
    end

    def run_canary
      wf = Production::Workflow.active.find(params[:wf_id])
      take_id = params[:take_id].presence || Triptych::Take.first&.id
      raise Triptych::Error, "No Take available for Canary Run" unless take_id

      run = Production::WorkflowRun.create!(
        parent_id: wf.id,
        group_id: wf.id,
        name: "#{wf.slug} — Canary",
        run_kind: "canary",
        take_ids: [take_id.to_s]
      )
      if ActiveModel::Type::Boolean.new.cast(params[:sync])
        Triptych::WorkflowBatchJob.perform_now(workflow_run_id: run.id)
      else
        Triptych::WorkflowBatchJob.perform_later(workflow_run_id: run.id)
      end
      render json: { ok: true, run: { id: run.id, status: run.reload.status, summary: run.summary }, workflow: serialize_workflow(wf.reload) }
    rescue StandardError => e
      render json: { ok: false, error: e.message }, status: :unprocessable_entity
    end

    def approve_canary
      wf = Production::Workflow.active.find(params[:wf_id])
      wf.approve_canary!(take_id: params[:take_id].presence)
      render json: { ok: true, workflow: serialize_workflow(wf) }
    rescue StandardError => e
      render json: { ok: false, error: e.message }, status: :unprocessable_entity
    end

    def run_batch
      wf = Production::Workflow.active.find(params[:wf_id])
      Production::Governance.check_canary_gate!(wf)

      take_ids = Array(params[:take_ids]).reject(&:blank?)
      take_ids = Triptych::Take.limit(25).pluck(:id).map(&:to_s) if take_ids.empty?
      raise Triptych::Error, "No Takes selected for batch replay" if take_ids.empty?

      run = Production::WorkflowRun.create!(
        parent_id: wf.id,
        group_id: wf.id,
        name: "#{wf.slug} — Batch (#{take_ids.size} takes)",
        run_kind: "batch",
        take_ids: take_ids
      )
      Triptych::WorkflowBatchJob.perform_later(workflow_run_id: run.id)
      render json: { ok: true, run: { id: run.id, status: run.status, take_count: take_ids.size } }, status: :accepted
    rescue StandardError => e
      render json: { ok: false, error: e.message }, status: :unprocessable_entity
    end

    private

    def render_workspace(session)
      works = load_works
      presets = obj_ready? ? Production::StudioPreset.active.ordered.to_a : []
      workflows = obj_ready? ? Production::Workflow.active.ordered.to_a : []
      turns = session ? session.turns.to_a : []
      controls = Prompts.registry.find_by_domain("producer")
      prompt_presets = obj_ready? ? Prompts::Preset.active.where(frmt: "producer").ordered.to_a : []

      bridge = session ? resolve_bridge(session) : nil
      snapshot = bridge ? Production::ProjectDiffer.snapshot(bridge) : (session&.last_reaper_snapshot || Production::ProjectDiffer.empty_snapshot)
      diff = session ? Production::ProjectDiffer.diff(session.last_reaper_snapshot, snapshot) : { "changed" => false, "summary_lines" => [] }

      render html: Triptych::Views::ProductionStudio.new(
        sessions: @sessions || [],
        session: session,
        turns: turns,
        presets: presets,
        workflows: workflows,
        works: works,
        controls: controls,
        prompt_presets: prompt_presets,
        snapshot: snapshot,
        diff: diff
      ).render_in(view_context), layout: false
    end

    def resolve_bridge(session)
      return nil unless Adapters::Daw.scythe_available?

      Adapters::Daw.bridge(instance: (session&.scythe_instance.presence || "default").to_sym)
    rescue StandardError
      nil
    end

    def obj_ready?
      SchemaBridge.ensure_models!
      ::Obj.connection.data_source_exists?("objs")
    rescue StandardError
      false
    end

    def load_works
      return [] unless defined?(Triptych::Work)
      return [] unless Triptych::Work.connection.data_source_exists?("triptych_works")

      Triptych::Work.includes(:takes).order(:title).to_a
    rescue StandardError
      []
    end

    def serialize_session(sess)
      {
        id: sess.id,
        name: sess.name,
        work_id: sess.work_id,
        take_id: sess.take_id,
        scythe_instance: sess.scythe_instance,
        tool_profile: sess.tool_profile,
        status: sess.status,
        last_reaper_snapshot: sess.last_reaper_snapshot,
        turns: sess.turns.map { |t| serialize_turn(t) }
      }
    end

    def serialize_turn(t)
      {
        id: t.id,
        seq: t.seq,
        role: t.role,
        status: t.status,
        content: t.content,
        reaper_diff_before: t.reaper_diff_before,
        tool_calls: t.tool_calls,
        undo_label: t.undo_label,
        duration_ms: t.duration_ms,
        error_message: t.error_message,
        created_at: t.created_at&.iso8601
      }
    end

    def serialize_preset(p)
      {
        id: p.id,
        slug: p.slug,
        name: p.name,
        kind: p.kind.to_s,
        target_role: p.target_role,
        plugins: p.plugin_names,
        summary: p.summary_line,
        fx_manifest: p.payload&.dig("fx_manifest") || []
      }
    end

    def serialize_workflow(wf)
      {
        id: wf.id,
        slug: wf.slug,
        description: wf.description,
        canary_status: wf.canary_status,
        canary_approved: wf.canary_approved?,
        step_count: Array(wf.recipe_hash&.dig("steps")).size
      }
    end

    def permit_hash(raw)
      return {} unless raw
      return raw.to_unsafe_h if raw.respond_to?(:to_unsafe_h)
      return raw.to_h if raw.respond_to?(:to_h)

      {}
    end
  end
end
