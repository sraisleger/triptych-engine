# frozen_string_literal: true

module Triptych
  module Prompts
    # Stores winning `(control_name, value, prompt, response)` observations in
    # memory and optionally mirrors them to `Triptych::Prompts::SkillExample`
    # (`objs` table) when an ActiveRecord connection is active.
    class SkillMemory
      def initialize
        @entries = Hash.new { |h, k| h[k] = [] }
      end

      def record(control_name, value, prompt, response, domain: "general", asset_ref: nil, persist: true)
        key = control_name.to_s
        entry = {
          control: key,
          value: value,
          prompt: prompt.to_s,
          response: response.to_s,
          domain: domain.to_s,
          asset_ref: asset_ref,
          timestamp: Time.now.utc.iso8601
        }
        @entries[key] << entry

        if persist && db_available?
          SkillExample.create!(
            name: key,
            frmt: domain.to_s,
            content: prompt.to_s,
            summary: response.to_s,
            status: "keeper",
            value: value,
            asset_ref: asset_ref
          )
        end

        entry
      end

      def get_examples(control_name, near_value: nil, limit: 3)
        key = control_name.to_s
        pool = combined_entries(key)
        return [] if pool.empty?

        sorted = if near_value.nil?
          pool.reverse
        elsif numeric?(near_value)
          target = near_value.to_f
          pool.sort_by { |e| numeric?(e[:value]) ? (e[:value].to_f - target).abs : Float::INFINITY }
        else
          pool.select { |e| e[:value].to_s == near_value.to_s }
        end

        sorted.first(limit)
      end

      def to_skill_fragment(control_name, near_value: nil, limit: 2)
        exs = get_examples(control_name, near_value: near_value, limit: limit)
        return nil if exs.empty?

        formatted = exs.map.with_index(1) do |ex, idx|
          "  #{idx}. [#{control_name}=#{ex[:value]}] Output excerpt: #{ex[:response].tr("\n", ' ')[0, 180]}"
        end.join("\n")

        "LEARNED KEEPER EXAMPLES FOR #{control_name}:\n#{formatted}"
      end

      private

      def combined_entries(key)
        mem = @entries[key].dup
        if db_available?
          db_rows = SkillExample.active.where(name: key).order(created_at: :desc).limit(20).map do |row|
            {
              control: row.name,
              value: row.value,
              prompt: row.content.to_s,
              response: row.summary.to_s,
              domain: row.frmt.to_s,
              asset_ref: row.asset_ref
            }
          end
          mem.concat(db_rows)
        end
        mem.uniq { |e| [e[:value].to_s, e[:response]] }
      end

      def db_available?
        SchemaBridge.ensure_models!
        ::Obj.connection.data_source_exists?("objs")
      rescue StandardError
        false
      end

      def numeric?(val)
        return true if val.is_a?(Numeric)

        Float(val.to_s)
        true
      rescue ArgumentError, TypeError
        false
      end
    end
  end
end
