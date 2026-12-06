# frozen_string_literal: true

module Triptych
  module Divination
    # Normalizes an I Ching cast for UI display and for the tarot Dealer's
    # hexagram_state parameter. WritersRoom remains the source of the
    # dictionary, transformed hexagram, and trigram metadata.
    class HexagramCast
      DEFAULT_SEQ = 18

      attr_reader :seq, :changing_lines

      def self.random
        cast = WritersRoom::Engines::Divination::IChingData.cast
        new(seq: cast.dig(:primary, :seq), changing_lines: cast[:changing_lines])
      end

      def initialize(seq: nil, changing_lines: [])
        @seq = seq.nil? ? DEFAULT_SEQ : seq.to_i.clamp(1, 64)
        @seq = DEFAULT_SEQ unless WritersRoom::Engines::Divination::IChingData.find_by_seq(@seq)
        @changing_lines = Array(changing_lines).map(&:to_i).select { |line| line.between?(1, 6) }.uniq.sort
      end

      def call
        primary = WritersRoom::Engines::Divination::IChingData.find_by_seq(seq)
        transformed = changing_lines.any? ? WritersRoom::Engines::Divination::IChingData.transformed_hexagram(seq, changing_lines) : primary

        {
          primary: primary,
          transformed: transformed || primary,
          changing_lines: changing_lines,
          signature: primary[:signature],
          upper_trigram: primary[:trigram_above],
          lower_trigram: primary[:trigram_below],
          template: WritersRoom::Engines::Tarot::SpreadTemplates.template_for(state),
          state: state
        }
      end

      def state
        { seq: seq, changing_lines: changing_lines }
      end
    end
  end
end
