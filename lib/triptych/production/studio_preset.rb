# frozen_string_literal: true

require "fileutils"
require "yaml"

Triptych::SchemaBridge.ensure_models!

module Triptych
  module Production
    # Persisted ear-tuned REAPER preset bridged onto VAMP's `objs` table.
    # Wraps `Vybz::Preset` (`fx_manifest` + sanitized `<FXCHAIN>`/`<TRACK>` chunk)
    # and optionally mirrors to `data/presets/*.yml`.
    class StudioPreset < ::Obj
      data_attr :slug, default: nil
      data_attr :target_role, default: "general"
      data_attr :style_tags, default: []
      data_attr :payload, default: {}
      data_attr :source_work_id, default: nil
      data_attr :notes, default: nil

      before_validation :ensure_slug!

      def kind
        (frmt.presence || "fx_chain").to_sym
      end

      def kind=(val)
        self.frmt = val.to_s
      end

      def to_vybz_preset
        require "vybz/preset"
        ::Vybz::Preset.from_h((payload || {}).merge("name" => name, "kind" => kind.to_s, "target_role" => target_role, "notes" => notes))
      end

      def plugin_names
        Array(payload&.dig("fx_manifest")).map { |fx| fx["name"].to_s }
      end

      def summary_line
        to_vybz_preset.summary_line
      rescue StandardError
        plugin_names.join(" → ")
      end

      def apply_to_track!(bridge, track_ref, mode: :replace, param_overrides: {})
        to_vybz_preset.apply_to_track(bridge, track_ref, mode: mode, param_overrides: param_overrides)
      end

      def sync_yaml!(dir: Production.presets_dir)
        FileUtils.mkdir_p(dir)
        path = File.join(dir, "#{slug}.yml")
        File.write(path, to_vybz_preset.to_yaml)
        path
      end

      def self.capture_from_track!(bridge, track_ref, name: nil, kind: :fx_chain, target_role: "general", fx_index: nil, source_work_id: nil, style_tags: [], notes: nil, sync_yaml: true)
        require "vybz/preset"
        vp = ::Vybz::Preset.capture_track(
          bridge,
          track_ref,
          kind: kind,
          name: name,
          target_role: target_role,
          fx_index: fx_index,
          notes: notes
        )
        slug_val = parameterize_slug(vp.name)
        record = active.where("json_extract(data, '$.slug') = ?", slug_val).first || new
        record.name = vp.name
        record.frmt = vp.kind.to_s
        record.status = "active"
        record.slug = slug_val
        record.target_role = (target_role || "general").to_s
        record.style_tags = Array(style_tags).map(&:to_s)
        record.source_work_id = source_work_id&.to_s
        record.notes = notes&.to_s
        record.payload = vp.to_h
        record.save!
        record.sync_yaml! if sync_yaml
        record
      end

      def self.find_by_slug_or_id(ref)
        return nil if ref.blank?

        active.find_by(id: ref.to_s) ||
          active.where("json_extract(data, '$.slug') = ?", ref.to_s).first ||
          active.find_by("LOWER(name) = ?", ref.to_s.downcase)
      end

      def self.parameterize_slug(str)
        s = str.to_s.downcase.gsub(/[^a-z0-9]+/, "-").gsub(/\A-|-\z/, "")
        s.empty? ? "preset-#{SecureRandom.hex(4)}" : s
      end

      private

      def ensure_slug!
        self.slug = self.class.parameterize_slug(name) if slug.blank? && name.present?
      end
    end
  end
end
