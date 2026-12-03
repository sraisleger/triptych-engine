# frozen_string_literal: true

module Triptych
  class LyricsController < ApplicationController
    skip_forgery_protection if: -> { request.format.json? || request.content_type&.include?("application/json") }

    def index
      Prompts.seed_defaults! if obj_ready?
      works = load_works
      work = resolve_work(works)
      versions = work ? Lyrics::Document.for_work(work) : Lyrics::Document.active.where(owner_id: nil).order(updated_at: :desc).to_a

      active_doc = if params[:id].present?
        Lyrics::Document.active.find_by(id: params[:id])
      else
        versions.first
      end

      active_doc&.hydrate_tree!
      render_workspace(works: works, work: work, versions: versions, document: active_doc)
    end

    def show
      Prompts.seed_defaults! if obj_ready?
      doc = Lyrics::Document.active.find(params[:id])
      doc.hydrate_tree!

      respond_to do |format|
        format.json { render json: serialize_document(doc) }
        format.html do
          works = load_works
          work = doc.work
          versions = work ? Lyrics::Document.for_work(work) : Lyrics::Document.active.where(owner_id: nil).order(updated_at: :desc).to_a
          render_workspace(works: works, work: work, versions: versions, document: doc)
        end
      end
    end

    def create
      work_id = params[:work_id].presence
      version_kind = params[:version_kind].presence_in(Lyrics::VERSION_KINDS) || "draft"
      title = params[:title].to_s.strip
      if title.empty? && work_id && defined?(Triptych::Work)
        title = Triptych::Work.find_by(id: work_id)&.title.to_s
      end
      title = "Untitled Song" if title.empty?

      raw_text = params[:content].presence || "[Verse 1]\nWrite your opening line here\n\n[Chorus]\nCarry the hook into the night"

      doc = Lyrics::Document.create!(
        owner_id: work_id&.to_s,
        frmt: version_kind == "canonical" ? "draft" : version_kind,
        name: title,
        bpm: params[:bpm].presence&.to_f,
        musical_key: params[:musical_key].presence,
        meter: params[:meter].presence || "4/4",
        active_controls: permit_hash(params[:controls])
      )
      doc.parse_content!(raw_text)
      doc.promote_to_canonical! if version_kind == "canonical"

      respond_to do |format|
        format.json { render json: serialize_document(doc), status: :created }
        format.html { redirect_to "/trip/lyrics/#{doc.id}" }
      end
    end

    def update
      doc = Lyrics::Document.active.find(params[:id])
      doc.title = params[:title] if params.key?(:title) && params[:title].present?
      doc.summary = params[:summary] if params.key?(:summary)
      doc.bpm = params[:bpm].to_f if params[:bpm].present?
      doc.musical_key = params[:musical_key] if params.key?(:musical_key)
      doc.meter = params[:meter] if params[:meter].present?
      doc.active_controls = permit_hash(params[:controls]) if params.key?(:controls)

      if params.key?(:content)
        doc.parse_content!(params[:content].to_s)
      else
        doc.save!
      end

      render json: serialize_document(doc.hydrate_tree!)
    end

    def destroy
      doc = Lyrics::Document.active.find(params[:id])
      work_id = doc.owner_id
      doc.soft_delete!
      redirect_to(work_id ? "/trip/works/#{work_id}/lyrics" : "/trip/lyrics")
    end

    def promote
      doc = Lyrics::Document.active.find(params[:id])
      doc.promote_to_canonical!
      render json: { ok: true, id: doc.id, version_kind: doc.version_kind, theme_tags: doc.theme_tags }
    end

    def fork_alt
      source = Lyrics::Document.active.find(params[:id])
      alignment = params[:alignment].presence || "fem_to_masc"
      alt_doc = Lyrics::AnalysisService.new.derive_alt_version!(
        source,
        alignment: alignment,
        notes: params[:notes].presence,
        controls: permit_hash(params[:controls])
      )
      render json: { ok: true, redirect_url: "/trip/lyrics/#{alt_doc.id}", document: serialize_document(alt_doc) }
    end

    def fork_ext
      source = Lyrics::Document.active.find(params[:id])
      extra = Array(params[:extra_sections]).reject(&:blank?)
      extra = ["Verse 3", "Bridge (Extended)", "Outro Coda"] if extra.empty?
      ext_doc = Lyrics::AnalysisService.new.derive_ext_version!(
        source,
        extra_sections: extra,
        notes: params[:notes].presence,
        controls: permit_hash(params[:controls])
      )
      render json: { ok: true, redirect_url: "/trip/lyrics/#{ext_doc.id}", document: serialize_document(ext_doc) }
    end

    def analyze
      doc = Lyrics::Document.active.find(params[:id])
      result = Lyrics::AnalysisService.new.analyze_document!(
        doc,
        controls: permit_hash(params[:controls]),
        force: ActiveModel::Type::Boolean.new.cast(params[:force])
      )
      render json: {
        ok: true,
        cached: result[:cached],
        llm_calls: result[:llm_calls],
        document: serialize_document(result[:document])
      }
    rescue StandardError => e
      render json: { ok: false, error: e.message }, status: :unprocessable_entity
    end

    def revise
      doc = Lyrics::Document.active.find(params[:id])
      res = Lyrics::AnalysisService.new.suggest_revisions(
        doc,
        goal: params[:goal].presence || "Tighten meter and fill any [___] blanks",
        section_id: params[:section_id].presence,
        controls: permit_hash(params[:controls])
      )
      render json: { ok: true, result: res }
    rescue StandardError => e
      render json: { ok: false, error: e.message }, status: :unprocessable_entity
    end

    def cascade
      doc = Lyrics::Document.active.find(params[:id])
      impacts = doc.cascade_impact_for(params[:node_id].to_s)
      render json: { ok: true, node_id: params[:node_id], impacts: impacts }
    end

    private

    def obj_ready?
      SchemaBridge.ensure_models!
      ::Obj.connection.data_source_exists?("objs")
    rescue StandardError
      false
    end

    def load_works
      return [] unless defined?(Triptych::Work)
      return [] unless Triptych::Work.connection.data_source_exists?("triptych_works")

      Triptych::Work.order(:title).to_a
    rescue StandardError
      []
    end

    def resolve_work(works)
      if params[:work_id].present?
        works.find { |w| w.id.to_s == params[:work_id].to_s }
      else
        works.first
      end
    end

    def render_workspace(works:, work:, versions:, document:)
      controls = Prompts.registry.find_by_domain("lyrics")
      presets = obj_ready? ? Prompts::Preset.active.where(frmt: "lyrics").ordered.to_a : Prompts::DEFAULT_PRESETS.select { |p| p[:domain] == "lyrics" }

      render html: Triptych::Views::LyricsStudio.new(
        works: works,
        work: work,
        versions: versions,
        document: document,
        controls: controls,
        presets: presets
      ).render_in(view_context), layout: false
    end

    def serialize_document(doc)
      {
        id: doc.id,
        title: doc.title,
        work_id: doc.work_id,
        version_kind: doc.version_kind,
        variant_kind: doc.variant_kind,
        target_gender: doc.target_gender,
        summary: doc.summary,
        bpm: doc.bpm,
        musical_key: doc.musical_key,
        meter: doc.meter,
        theme_tags: doc.theme_tags,
        section_count: doc.section_count,
        line_count: doc.line_count,
        word_count: doc.word_count,
        markdown: doc.to_markdown,
        sections: doc.sections.map do |sec|
          {
            id: sec.id,
            seq: sec.seq,
            label: sec.label,
            kind: sec.section_kind,
            is_extended_addition: sec.is_extended_addition,
            lines: sec.lines.map do |ln|
              {
                id: ln.id,
                seq: ln.seq,
                text: ln.text,
                syllable_count: ln.syllable_count,
                stress_pattern: ln.stress_pattern,
                rhyme_key: ln.rhyme_key,
                words: ln.words.map do |w|
                  {
                    id: w.id,
                    seq: w.seq,
                    surface: w.surface,
                    stem: w.stem,
                    syllables: w.syllables,
                    rhyme_tail: w.rhyme_tail,
                    gender_role: w.gender_role
                  }
                end
              }
            end
          }
        end,
        links: doc.links.map do |lk|
          {
            id: lk.id,
            kind: lk.kind,
            src_id: lk.src_id,
            dst_id: lk.dst_id,
            label: lk.label,
            note: lk.note,
            cascade_warning: lk.cascade_warning
          }
        end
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
