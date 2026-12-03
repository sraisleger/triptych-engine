# frozen_string_literal: true

module Triptych
  module Prompts
    # Declarative behavioral/aesthetic prompt control supporting `:dial`
    # (0..10), `:bipolar` (-1.0..1.0), and `:categorical` (named choices) scales
    # with range anchors and examples for LLM interpolation.
    class Control
      attr_reader :name, :description, :type, :scale, :categories, :range_anchors,
                  :examples, :scenario, :domain, :default_value, :tags

      def initialize(definition)
        defn = definition.transform_keys(&:to_sym)
        @name = (defn[:control] || defn[:name]).to_s
        @description = defn[:description].to_s
        @type = (defn[:type] || :dial).to_sym
        @domain = (defn[:domain] || "general").to_s
        @range_anchors = stringify_or_keep_keys(defn[:range] || {})
        @examples = defn[:examples] || {}
        @scenario = defn[:scenario]
        @tags = Array(defn[:tags]).map(&:to_sym)

        if @type == :categorical
          @categories = Array(defn[:categories] || @range_anchors.keys.map(&:to_s))
          @scale = @categories
          @default_value = (defn[:default] || @categories.first).to_s
        else
          @scale = parse_scale(defn[:scale])
          @categories = []
          @default_value = defn.key?(:default) ? defn[:default] : midpoint(@scale)
        end
      end

      def to_prompt_fragment(value)
        lines = ["CONTROL ACTIVATION: #{@name} = #{value} (#{@type})"]
        lines << "Intent: #{@description}" unless @description.empty?
        lines << "Anchors: #{format_anchors}" unless @range_anchors.empty?
        if (ex = nearest_example(value))
          lines << "Reference example (#{ex[0]}): #{ex[1]}"
        end
        lines.join("\n")
      end

      def serialize
        {
          control: @name,
          description: @description,
          type: @type,
          domain: @domain,
          scale: @scale.is_a?(Range) ? "#{@scale.begin}..#{@scale.end}" : @categories,
          categories: @categories,
          default: @default_value,
          range: @range_anchors,
          examples: @examples,
          tags: @tags
        }
      end

      private

      def stringify_or_keep_keys(hash)
        hash.each_with_object({}) do |(k, v), out|
          key = k.is_a?(Symbol) ? k.to_s : k
          out[key] = v
        end
      end

      def parse_scale(scale_def)
        case scale_def
        when Range
          scale_def
        when String
          if scale_def =~ /\A(-?\d+(?:\.\d+)?)\.\.(-?\d+(?:\.\d+)?)\z/
            b = Regexp.last_match(1)
            e = Regexp.last_match(2)
            Range.new(b.include?(".") ? b.to_f : b.to_i, e.include?(".") ? e.to_f : e.to_i)
          else
            @type == :bipolar ? (-1.0..1.0) : (0..10)
          end
        else
          @type == :bipolar ? (-1.0..1.0) : (0..10)
        end
      end

      def midpoint(range)
        mid = (range.begin + range.end) / 2.0
        range.begin.is_a?(Float) || range.end.is_a?(Float) ? mid.round(2) : mid.round
      end

      def format_anchors
        @range_anchors.map { |k, desc| "#{k}: #{desc}" }.join(" | ")
      end

      def nearest_example(value)
        return nil if @examples.empty?
        return [value, @examples[value.to_s] || @examples[value.to_sym]] if @type == :categorical && (@examples.key?(value.to_s) || @examples.key?(value.to_sym))
        return nil if @type == :categorical

        num = value.to_f
        @examples.min_by { |k, _| (k.to_s.to_f - num).abs }
      end
    end
  end
end
