# frozen_string_literal: true

module Triptych
  class PromptsController < ApplicationController
    skip_forgery_protection if: -> { request.format.json? || request.content_type&.include?("application/json") }

    def index
      Prompts.seed_defaults! if obj_table_ready?
      reg = Prompts.registry
      domains = reg.domains
      domain = params[:domain].presence_in(domains) || "lyrics"

      respond_to do |format|
        format.json { render json: reg.to_hypermedia }
        format.html do
          controls = reg.find_by_domain(domain)
          presets = load_presets(domain)
          templates = load_templates(domain)
          active_tpl = templates.first
          preview = build_preview(active_tpl)

          render html: Triptych::Views::PromptsStudio.new(
            domain: domain,
            domains: domains,
            controls: controls,
            presets: presets,
            templates: templates,
            active_template: active_tpl,
            compiled_preview: preview
          ).render_in(view_context), layout: false
        end
      end
    end

    def compile
      base = params[:base_prompt].to_s
      slots = permit_hash(params[:slots])
      controls = permit_hash(params[:controls])

      builder = Prompts.builder.prompt(base).slots(slots).with_controls(controls)
      builder.with_skill_memory if ActiveModel::Type::Boolean.new.cast(params[:include_skill_memory])

      render json: builder.to_h
    rescue ArgumentError => e
      render json: { error: e.message }, status: :unprocessable_entity
    end

    def create_preset
      name = params[:name].to_s.strip
      return render(json: { error: "Preset name required" }, status: :unprocessable_entity) if name.empty?

      domain = params[:domain].presence || "lyrics"
      controls = permit_hash(params[:controls])
      slots = permit_hash(params[:slots])

      preset = Prompts::Preset.active.find_or_initialize_by(name: name)
      preset.domain = domain
      preset.description = params[:description].to_s
      preset.control_values = controls
      preset.slot_values = slots
      preset.status = "active"
      preset.save!

      render json: { ok: true, preset: preset.to_export_hash }
    end

    def record_example
      control_name = params[:control].to_s
      entry = Prompts.registry.skill_memory.record(
        control_name,
        params[:value],
        params[:prompt].to_s,
        params[:response].to_s,
        domain: params[:domain].presence || "lyrics",
        asset_ref: params[:asset_ref]
      )
      render json: { ok: true, example: entry }
    end

    private

    def obj_table_ready?
      SchemaBridge.ensure_models!
      ::Obj.connection.data_source_exists?("objs")
    rescue StandardError
      false
    end

    def load_presets(domain)
      if obj_table_ready?
        Prompts::Preset.active.where(frmt: domain).ordered.to_a
      else
        Prompts::DEFAULT_PRESETS.select { |p| p[:domain] == domain }
      end
    end

    def load_templates(domain)
      if obj_table_ready?
        Prompts::Template.active.where(frmt: domain).ordered.to_a
      else
        Prompts::DEFAULT_TEMPLATES.select { |t| t[:domain] == domain }
      end
    end

    def build_preview(tpl)
      return "" unless tpl

      if tpl.respond_to?(:render)
        tpl.render
      else
        Prompts.builder.prompt(tpl[:body]).with_controls(tpl[:active_controls] || {}).build
      end
    end

    def permit_hash(raw)
      return {} unless raw
      return raw.to_unsafe_h if raw.respond_to?(:to_unsafe_h)
      return raw.to_h if raw.respond_to?(:to_h)

      {}
    end
  end
end
