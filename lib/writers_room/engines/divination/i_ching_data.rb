module WritersRoom
  module Engines
    module Divination
      module IChingData
        extend self

        DICTIONARY = [
          { signature: '111111', seq: 1,  name: 'Force',              trigram_above: 'Heaven', trigram_below: 'Heaven' },
          { signature: '000000', seq: 2,  name: 'Field',              trigram_above: 'Earth',  trigram_below: 'Earth' },
          { signature: '100010', seq: 3,  name: 'Sprouting',          trigram_above: 'Water',  trigram_below: 'Thunder' },
          { signature: '010001', seq: 4,  name: 'Enveloping',         trigram_above: 'Mountain', trigram_below: 'Water' },
          { signature: '111010', seq: 5,  name: 'Attending',          trigram_above: 'Water',  trigram_below: 'Heaven' },
          { signature: '010111', seq: 6,  name: 'Arguing',            trigram_above: 'Heaven', trigram_below: 'Water' },
          { signature: '010000', seq: 7,  name: 'Leading',            trigram_above: 'Earth',  trigram_below: 'Water' },
          { signature: '000010', seq: 8,  name: 'Grouping',           trigram_above: 'Water',  trigram_below: 'Earth' },
          { signature: '111011', seq: 9,  name: 'Small Accumulating', trigram_above: 'Wind',   trigram_below: 'Heaven' },
          { signature: '110111', seq: 10, name: 'Treading',           trigram_above: 'Heaven', trigram_below: 'Lake' },
          { signature: '111000', seq: 11, name: 'Pervading',          trigram_above: 'Earth',  trigram_below: 'Heaven' },
          { signature: '000111', seq: 12, name: 'Obstruction',        trigram_above: 'Heaven', trigram_below: 'Earth' },
          { signature: '101111', seq: 13, name: 'Concording People',  trigram_above: 'Heaven', trigram_below: 'Fire' },
          { signature: '111101', seq: 14, name: 'Great Possessing',   trigram_above: 'Fire',   trigram_below: 'Heaven' },
          { signature: '001000', seq: 15, name: 'Humbling',           trigram_above: 'Earth',  trigram_below: 'Mountain' },
          { signature: '000100', seq: 16, name: 'Providing-For',      trigram_above: 'Thunder', trigram_below: 'Earth' },
          { signature: '100110', seq: 17, name: 'Following',          trigram_above: 'Lake',   trigram_below: 'Thunder' },
          { signature: '011001', seq: 18, name: 'Corrupting',         trigram_above: 'Mountain', trigram_below: 'Wind' },
          { signature: '110000', seq: 19, name: 'Nearing',            trigram_above: 'Earth',  trigram_below: 'Lake' },
          { signature: '000011', seq: 20, name: 'Viewing',            trigram_above: 'Wind',   trigram_below: 'Earth' },
          { signature: '100101', seq: 21, name: 'Gnawing Bite',       trigram_above: 'Fire',   trigram_below: 'Thunder' },
          { signature: '101001', seq: 22, name: 'Adorning',           trigram_above: 'Mountain', trigram_below: 'Fire' },
          { signature: '000001', seq: 23, name: 'Stripping',          trigram_above: 'Mountain', trigram_below: 'Earth' },
          { signature: '100000', seq: 24, name: 'Returning',          trigram_above: 'Earth',  trigram_below: 'Thunder' },
          { signature: '100111', seq: 25, name: 'Without Embroiling', trigram_above: 'Heaven', trigram_below: 'Thunder' },
          { signature: '111001', seq: 26, name: 'Great Accumulating', trigram_above: 'Mountain', trigram_below: 'Heaven' },
          { signature: '100001', seq: 27, name: 'Swallowing',         trigram_above: 'Mountain', trigram_below: 'Thunder' },
          { signature: '011110', seq: 28, name: 'Great Exceeding',    trigram_above: 'Lake',   trigram_below: 'Wind' },
          { signature: '010010', seq: 29, name: 'Gorge',              trigram_above: 'Water',  trigram_below: 'Water' },
          { signature: '101101', seq: 30, name: 'Radiance',           trigram_above: 'Fire',   trigram_below: 'Fire' },
          { signature: '001110', seq: 31, name: 'Conjoining',         trigram_above: 'Lake',   trigram_below: 'Mountain' },
          { signature: '011100', seq: 32, name: 'Persevering',        trigram_above: 'Thunder', trigram_below: 'Wind' },
          { signature: '001111', seq: 33, name: 'Retiring',           trigram_above: 'Heaven', trigram_below: 'Mountain' },
          { signature: '111100', seq: 34, name: 'Great Invigorating', trigram_above: 'Thunder', trigram_below: 'Heaven' },
          { signature: '000101', seq: 35, name: 'Prospering',         trigram_above: 'Fire',   trigram_below: 'Earth' },
          { signature: '101000', seq: 36, name: 'Brightness Hiding',  trigram_above: 'Earth',  trigram_below: 'Fire' },
          { signature: '101011', seq: 37, name: 'Dwelling People',    trigram_above: 'Wind',   trigram_below: 'Fire' },
          { signature: '110101', seq: 38, name: 'Polarising',         trigram_above: 'Fire',   trigram_below: 'Lake' },
          { signature: '001010', seq: 39, name: 'Limping',            trigram_above: 'Water',  trigram_below: 'Mountain' },
          { signature: '010100', seq: 40, name: 'Taking-Apart',       trigram_above: 'Thunder', trigram_below: 'Water' },
          { signature: '110001', seq: 41, name: 'Diminishing',        trigram_above: 'Mountain', trigram_below: 'Lake' },
          { signature: '100011', seq: 42, name: 'Augmenting',         trigram_above: 'Lake',   trigram_below: 'Wind' },
          { signature: '111110', seq: 43, name: 'Parting',            trigram_above: 'Lake',   trigram_below: 'Heaven' },
          { signature: '011111', seq: 44, name: 'Coupling',           trigram_above: 'Heaven', trigram_below: 'Wind' },
          { signature: '000110', seq: 45, name: 'Clustering',         trigram_above: 'Lake',   trigram_below: 'Earth' },
          { signature: '011000', seq: 46, name: 'Ascending',          trigram_above: 'Earth',  trigram_below: 'Wind' },
          { signature: '010110', seq: 47, name: 'Confining',          trigram_above: 'Lake',   trigram_below: 'Water' },
          { signature: '011010', seq: 48, name: 'Welling',            trigram_above: 'Water',  trigram_below: 'Wind' },
          { signature: '101110', seq: 49, name: 'Skinning',           trigram_above: 'Lake',   trigram_below: 'Fire' },
          { signature: '011101', seq: 50, name: 'Holding',            trigram_above: 'Fire',   trigram_below: 'Wind' },
          { signature: '100100', seq: 51, name: 'Shake',              trigram_above: 'Thunder', trigram_below: 'Thunder' },
          { signature: '001001', seq: 52, name: 'Bound',              trigram_above: 'Mountain', trigram_below: 'Mountain' },
          { signature: '001011', seq: 53, name: 'Infiltrating',       trigram_above: 'Wind',   trigram_below: 'Mountain' },
          { signature: '110100', seq: 54, name: 'Converting The Maiden', trigram_above: 'Thunder', trigram_below: 'Lake' },
          { signature: '101100', seq: 55, name: 'Abounding',          trigram_above: 'Thunder', trigram_below: 'Fire' },
          { signature: '001101', seq: 56, name: 'Sojourning',         trigram_above: 'Fire',   trigram_below: 'Mountain' },
          { signature: '011011', seq: 57, name: 'Ground',             trigram_above: 'Wind',   trigram_below: 'Wind' },
          { signature: '110110', seq: 58, name: 'Open',               trigram_above: 'Lake',   trigram_below: 'Lake' },
          { signature: '010011', seq: 59, name: 'Dispersing',         trigram_above: 'Wind',   trigram_below: 'Water' },
          { signature: '110010', seq: 60, name: 'Articulating',       trigram_above: 'Water',  trigram_below: 'Lake' },
          { signature: '110011', seq: 61, name: 'Centre Confirming',  trigram_above: 'Wind',   trigram_below: 'Lake' },
          { signature: '001100', seq: 62, name: 'Small Exceeding',    trigram_above: 'Thunder', trigram_below: 'Mountain' },
          { signature: '101010', seq: 63, name: 'Already Fording',    trigram_above: 'Water',  trigram_below: 'Fire' },
          { signature: '010101', seq: 64, name: 'Not-Yet Fording',    trigram_above: 'Fire',   trigram_below: 'Water' }
        ].freeze

        LINE_MEANINGS = {
          1 => 'Emotional intuition that starts the process',
          2 => 'Conscious evaluation',
          3 => 'Circumstantial conditions, development',
          4 => 'Attempts to action, hidden variables',
          5 => 'Resolution',
          6 => 'Result of the process'
        }.freeze

        TRIGRAMS = {
          '111' => { name: 'Heaven',  element: 'Metal', attribute: 'Creative',    direction: 'South' },
          '000' => { name: 'Earth',   element: 'Earth',  attribute: 'Receptive',   direction: 'North' },
          '100' => { name: 'Thunder', element: 'Wood',   attribute: 'Arousing',    direction: 'East' },
          '010' => { name: 'Water',   element: 'Water',  attribute: 'Abysmal',     direction: 'West' },
          '001' => { name: 'Mountain', element: 'Earth', attribute: 'Keeping Still', direction: 'NE' },
          '101' => { name: 'Fire',    element: 'Fire',   attribute: 'Clinging',    direction: 'South' },
          '110' => { name: 'Lake',    element: 'Metal',  attribute: 'Joyous',      direction: 'West' },
          '011' => { name: 'Wind',    element: 'Wood',   attribute: 'Gentle',      direction: 'SE' }
        }.freeze

        HOUSE_OF_HEAVEN = %w[1 44 33 12 20 23 35 14].freeze

        def all
          DICTIONARY
        end

        def find_by_seq(seq)
          DICTIONARY.find { |h| h[:seq] == seq.to_i }
        end

        def find_by_signature(sig)
          DICTIONARY.find { |h| h[:signature] == sig.to_s }
        end

        def find_by_name(name)
          DICTIONARY.find { |h| h[:name].downcase == name.to_s.downcase }
        end

        def apply_changing_lines(signature, *changing_lines)
          chars = signature.chars.map(&:to_i)
          changing_lines.each do |line|
            idx = line - 1
            chars[idx] = (chars[idx] - 1).abs if idx.between?(0, 5)
          end
          chars.map(&:to_s).join
        end

        def transformed_hexagram(seq, changing_lines)
          hex = find_by_seq(seq)
          return nil unless hex
          new_sig = apply_changing_lines(hex[:signature], *changing_lines)
          find_by_signature(new_sig)
        end

        def compliment(signature)
          chars = signature.chars.map { |ch| (ch.to_i - 1).abs.to_s }
          find_by_signature(chars.join)
        end

        def nuclear(signature)
          s = signature.chars
          lines = [s[1], s[2], s[3], s[2], s[3], s[4]]
          find_by_signature(lines.join)
        end

        def inverted(signature)
          s = signature.chars
          lines = [s[3], s[4], s[5], s[0], s[1], s[2]]
          find_by_signature(lines.join)
        end

        def reversed(signature)
          find_by_signature(signature.reverse)
        end

        def trigram_info(binary_string)
          TRIGRAMS[binary_string]
        end

        def above_trigram(hexagram)
          sig = hexagram.is_a?(Hash) ? hexagram[:signature] : find_by_seq(hexagram)[:signature]
          TRIGRAMS[sig[0..2]]
        end

        def below_trigram(hexagram)
          sig = hexagram.is_a?(Hash) ? hexagram[:signature] : find_by_seq(hexagram)[:signature]
          TRIGRAMS[sig[3..5]]
        end

        def line_meaning(line_number)
          LINE_MEANINGS[line_number]
        end

        def cast
          primary = rand(1..64)
          changing_count = rand(0..3)
          changing_lines = changing_count.times.map { rand(1..6) }.uniq
          transformed = changing_lines.any? ? transformed_hexagram(primary, changing_lines) : find_by_seq(primary)
          {
            primary: find_by_seq(primary),
            changing_lines: changing_lines,
            transformed: transformed
          }
        end

        def cast_by_time(datetime = Time.now)
          secs = (Time.now - datetime).to_i.abs
          binary = secs.to_s(2).chars
          binary = binary.last(18) if binary.size > 18
          while binary.size < 18
            binary.unshift('0')
          end
          past_sig   = binary[0..5].join
          present_sig = binary[6..11].join
          future_sig  = binary[12..17].join
          {
            past:    find_by_signature(past_sig),
            present: find_by_signature(present_sig),
            future:  find_by_signature(future_sig)
          }
        end
      end
    end
  end
end
