module WritersRoom
  class CuffRule < Struct.new(:name, :description, :kind, :value)
    def violated_by?(state)
      case kind
      when 'value'
        state[:cynicism] && state[:cynicism] > 7.0
      when 'belief'
        state[:trust] && state[:trust] < 2.0
      when 'boundary'
        state[:anxiety] && state[:anxiety] > 8.0
      else
        false
      end
    end
  end
end
