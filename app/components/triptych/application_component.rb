module Triptych
  class ApplicationComponent < Phlex::HTML
    include Phlex::Rails::Helpers::Routes
    include Phlex::Rails::Helpers::CSRFMetaTags
    include Phlex::Rails::Helpers::CSPMetaTag
    include Phlex::Rails::Helpers::JavascriptImportmapTags
    include RailsIcons::Helpers::IconHelper if defined?(RailsIcons)

    def icon(name, **options)
      return nil unless defined?(RailsIcons)
      raw(safe(super))
    rescue NoMethodError
      nil
    end

    def class_names(*tokens)
      result = []
      tokens.each do |t|
        case t
        when Hash
          t.each { |k, v| result << k.to_s if v }
        when Array
          result.concat(t.compact.map(&:to_s))
        when String, Symbol
          result << t.to_s
        end
      end
      result.compact.join(" ")
    end
  end
end
