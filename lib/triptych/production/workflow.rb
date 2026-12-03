# frozen_string_literal: true

require "fileutils"

Triptych::SchemaBridge.ensure_models!

module Triptych
  module Production
    # Persisted replayable workflow wrapping `Vybz::Recipe` (TAP-032),
    # bridged onto VAMP's `objs` table + YAML mirror in `data/workflows/`.
    class Workflow < ::Obj
      data_attr :slug, default: nil
      data_attr :recipe_hash, default: {}
      data_attr :canary_status, default: "untested" # untested | passed | approved | rejected
      data_attr :canary_take_id, default: nil
      data_attr :source_session_id, default: nil

      before_validation :ensure_workflow_defaults

      def to_recipe
        require "vybz/recipe"
        ::Vybz::Recipe.from_h(recipe_hash || {})
      end

      def canary_approved?
        canary_status.to_s == "approved"
      end

      def approve_canary!(take_id: nil)
        self.canary_status = "approved"
        self.canary_take_id = take_id.to_s if take_id
        save!
      end

      def runs
        WorkflowRun.active.where(parent_id: id).ordered
      end

      def sync_yaml!(dir: Production.workflows_dir)
        FileUtils.mkdir_p(dir)
        path = File.join(dir, "#{slug}.yml")
        File.write(path, to_recipe.to_yaml)
        path
      end

      def self.create_from_recipe!(recipe, source_session_id: nil, sync_yaml: true)
        recipe.validate!
        rec = active.where("json_extract(data, '$.slug') = ?", recipe.slug).first || new
        rec.name = recipe.slug
        rec.description = recipe.description
        rec.frmt = "recipe"
        rec.status = "active"
        rec.slug = recipe.slug
        rec.recipe_hash = recipe.to_h
        rec.source_session_id = source_session_id&.to_s
        rec.canary_status ||= "untested"
        rec.save!
        rec.sync_yaml! if sync_yaml
        rec
      end

      private

      def ensure_workflow_defaults
        self.frmt ||= "recipe"
        self.status ||= "active"
        self.slug = name.to_s.downcase.gsub(/[^a-z0-9]+/, "-") if slug.blank? && name.present?
      end
    end
  end
end
