module WritersRoom
  module Engines
    module Tarot
      module SpreadTemplates
        extend self

        TEMPLATES = {
          unchanging: {
            name: 'Stable Spread',
            description: 'Fixed card count, no transformation points',
            middle_cards: 1,
            phases: %i[opening rising_action resolution]
          },
          single_changing: {
            name: 'Transformation Spread',
            description: 'One transformation point in the narrative',
            middle_cards: 2,
            phases: %i[opening rising_action midpoint resolution]
          },
          multiple_changing: {
            name: 'Chaotic Spread',
            description: 'Multiple transformation points, unpredictable middle',
            middle_cards: 3,
            phases: %i[opening rising_action midpoint climax resolution]
          }
        }.freeze

        def template_for(hexagram_state)
          changing_lines = case hexagram_state
                           when Hash then hexagram_state[:changing_lines]&.size || 0
                           when Integer then hexagram_state
                           else 0
                           end

          case changing_lines
          when 0 then TEMPLATES[:unchanging]
          when 1 then TEMPLATES[:single_changing]
          else TEMPLATES[:multiple_changing]
          end
        end

        def template_names
          TEMPLATES.keys
        end
      end
    end
  end
end
