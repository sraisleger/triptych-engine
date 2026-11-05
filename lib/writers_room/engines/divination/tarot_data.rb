module WritersRoom
  module Engines
    module Divination
      module TarotData
        extend self

        SUIT_MAPPINGS = {
          wands:     { element: :fire,   season: :summer,  time_of_day: :morning, timing: :day   },
          cups:      { element: :water,  season: :autumn,  time_of_day: :evening, timing: :month },
          swords:    { element: :air,    season: :spring,  time_of_day: :midday,  timing: :week  },
          pentacles: { element: :earth,  season: :winter,  time_of_day: :night,   timing: :year  }
        }.freeze

        MAJOR_ARCANA = [
          { seq: 0,  name: 'The Fool',              rank: 0,  suit: 'major', keywords: %w[new beginnings innocence spontaneity free spirit adventure],
            upright: %w[new beginnings innocence spontaneity a free spirit adventure potential opportunity risk-taking faith trust],
            reversed: %w[recklessness risk-taking foolishness naivety impulsiveness lack of direction chaos],
            advice: %w[embrace new beginnings trust the journey take a leap of faith stay open to possibility] },
          { seq: 1,  name: 'The Magician',          rank: 1,  suit: 'major', keywords: %w[manifestation willpower skill creation power potential],
            upright: %w[manifestation willpower skill creation power potential resourcefulness desire action concentration],
            reversed: %w[manipulation trickery deceit lack of direction untapped talents waste of skill],
            advice: %w[harness your resources focus your will take action align intention with action] },
          { seq: 2,  name: 'The High Priestess',    rank: 2,  suit: 'major', keywords: %w[intuition mystery subconscious inner voice wisdom secrets],
            upright: %w[intuition mystery subconscious inner knowledge wisdom secrets the unknown intuition sacred feminine],
            reversed: %w[secrets withheld inner voice ignored repressed intuition withdrawal passivity],
            advice: %w[listen to your intuition trust inner wisdom seek hidden knowledge honor silence] },
          { seq: 3,  name: 'The Empress',           rank: 3,  suit: 'major', keywords: %w[abundance nurturing fertility nature motherhood creativity],
            upright: %w[abundance nurturing fertility nature motherhood creativity growth sensuality care],
            reversed: %w[dependence overprotective smothering creative block neglect emptiness],
            advice: %w[nurture yourself and others connect with nature express creativity embrace abundance] },
          { seq: 4,  name: 'The Emperor',           rank: 4,  suit: 'major', keywords: %w[authority structure control leadership fatherhood stability],
            upright: %w[authority structure control leadership fatherhood stability discipline protection rules],
            reversed: %w[domination rigidity control tyranny lack of discipline ineptness],
            advice: %w[establish structure take responsibility lead with authority build foundations] },
          { seq: 5,  name: 'The Hierophant',        rank: 5,  suit: 'major', keywords: %w[tradition spirituality religion convention beliefs teaching],
            upright: %w[tradition spirituality religion convention beliefs teaching guidance wisdom conformity],
            reversed: %w[rebellion unconventional freedom non-conformity new approaches challenging convention],
            advice: %w[seek guidance honor tradition find spiritual meaning teach others] },
          { seq: 6,  name: 'The Lovers',            rank: 6,  suit: 'major', keywords: %w[love harmony partnership choice union duality values],
            upright: %w[love harmony partnership choice union duality alignment values relationships],
            reversed: %w[disharmony imbalance misalignment bad choices separation conflict values mismatch],
            advice: %w[align your choices with your values honor partnerships seek harmony choose consciously] },
          { seq: 7,  name: 'The Chariot',           rank: 7,  suit: 'major', keywords: %w[victory willpower determination control drive success],
            upright: %w[victory willpower determination control drive success assertion overcoming obstacles],
            reversed: %w[lack of direction aggression scattered energy poor control defeat obstacles],
            advice: %w[maintain focus harness opposing forces drive forward with determination] },
          { seq: 8,  name: 'Strength',              rank: 8,  suit: 'major', keywords: %w[courage compassion inner strength patience fortitude mastery],
            upright: %w[courage compassion inner strength patience fortitude mastery self-control gentle power],
            reversed: %w[self-doubt weakness insecurity lack of self-control raw emotion temper],
            advice: %w[find your inner courage lead with compassion master yourself be patient] },
          { seq: 9,  name: 'The Hermit',            rank: 9,  suit: 'major', keywords: %w[introspection solitude wisdom inner guidance reflection search],
            upright: %w[introspection solitude wisdom inner guidance reflection search truth soul-searching],
            reversed: %w[isolation loneliness withdrawal alienation lost confusion],
            advice: %w[seek inner wisdom take time for solitude reflect deeply share your light] },
          { seq: 10, name: 'Wheel of Fortune',      rank: 10, suit: 'major', keywords: %w[change cycles fate destiny turning point luck opportunity],
            upright: %w[change cycles fate destiny turning point luck opportunity karma movement],
            reversed: %w[bad luck resistance to change breaking cycles setbacks delays],
            advice: %w[accept the cycles of change adapt to circumstances trust the process] },
          { seq: 11, name: 'Justice',               rank: 11, suit: 'major', keywords: %w[justice fairness truth cause effect law clarity accountability],
            upright: %w[justice fairness truth cause and effect law clarity accountability balance honesty],
            reversed: %w[injustice unfairness dishonesty lack of accountability corruption bias],
            advice: %w[seek truth act fairly accept consequences maintain balance] },
          { seq: 12, name: 'The Hanged Man',        rank: 12, suit: 'major', keywords: %w[surrender sacrifice new perspective pause letting go enlightenment],
            upright: %w[surrender sacrifice new perspective pause letting go enlightenment reversal suspension],
            reversed: %w[stalling indecision resistance delay stagnation self-sacrifice martyrdom],
            advice: %w[see from a new angle let go of control surrender to the process pause and reflect] },
          { seq: 13, name: 'Death',                 rank: 13, suit: 'major', keywords: %w[transformation endings transition change rebirth release renewal],
            upright: %w[transformation endings transition change rebirth release renewal letting go closure],
            reversed: %w[resistance to change stagnation inability to move on fear of change decay],
            advice: %w[embrace transformation release what no longer serves accept endings welcome renewal] },
          { seq: 14, name: 'Temperance',            rank: 14, suit: 'major', keywords: %w[balance moderation harmony patience blending synthesis alchemy],
            upright: %w[balance moderation harmony patience blending synthesis alchemy purpose meaning],
            reversed: %w[imbalance excess lack of harmony impatience realignment needed overindulgence],
            advice: %w[find balance practice moderation blend opposites be patient seek synthesis] },
          { seq: 15, name: 'The Devil',             rank: 15, suit: 'major', keywords: %w[bondage addiction materialism attachment shadow desires temptation],
            upright: %w[bondage addiction materialism attachment shadow desires temptation restriction unhealthy bonds],
            reversed: %w[release freedom breaking chains recovery awareness awakening liberation],
            advice: %w[recognize your chains face your shadow release attachments reclaim freedom] },
          { seq: 16, name: 'The Tower',             rank: 16, suit: 'major', keywords: %w[sudden change upheaval chaos revelation awakening destruction truth],
            upright: %w[sudden change upheaval chaos revelation awakening destruction truth breaking down structures],
            reversed: %w[fear of change avoiding disaster delayed destruction internal disruption],
            advice: %w[embrace the upheaval rebuild on truth accept sudden change let the old fall] },
          { seq: 17, name: 'The Star',              rank: 17, suit: 'major', keywords: %w[hope faith renewal inspiration healing guidance serenity],
            upright: %w[hope faith renewal inspiration healing guidance serenity spirituality connection],
            reversed: %w[despair discouragement lack of faith disconnection hopelessness feeling lost],
            advice: %w[hold onto hope trust the universe heal yourself inspire others] },
          { seq: 18, name: 'The Moon',              rank: 18, suit: 'major', keywords: %w[illusion fear subconscious dreams intuition mystery hidden],
            upright: %w[illusion fear subconscious dreams intuition mystery hidden things uncertainty imagination],
            reversed: %w[clarity truth revealed releasing fear overcoming confusion understanding],
            advice: %w[face your fears trust your intuition explore the unknown seek clarity] },
          { seq: 19, name: 'The Sun',               rank: 19, suit: 'major', keywords: %w[joy success positivity vitality warmth clarity abundance happiness],
            upright: %w[joy success positivity vitality warmth clarity abundance happiness truth celebration],
            reversed: %w[temporary sadness overly optimistic false success lack of joy delayed success],
            advice: %w[embrace joy shine your light celebrate success radiate positivity] },
          { seq: 20, name: 'Judgement',             rank: 20, suit: 'major', keywords: %w[judgement rebirth inner calling absolution renewal awakening reckoning],
            upright: %w[judgement rebirth inner calling absolution renewal awakening reckoning reflection redemption],
            reversed: %w[self-judgement doubt ignoring the call lack of self-awareness refusal to learn],
            advice: %w[heed the call reflect on your past forgive yourself and others rise renewed] },
          { seq: 21, name: 'The World',             rank: 21, suit: 'major', keywords: %w[completion fulfillment accomplishment wholeness integration achievement journey],
            upright: %w[completion fulfillment accomplishment wholeness integration achievement journey's end success],
            reversed: %w[incompletion lack of closure delay unfinished business shortcuts],
            advice: %w[celebrate completion integrate your lessons begin anew embrace wholeness] }
        ].freeze

        MINOR_RANKS = %w[Ace Two Three Four Five Six Seven Eight Nine Ten Page Knight Queen King].freeze

        SUITS = %w[wands cups swords pentacles].freeze

        def default_minor_keywords(suit, rank_name)
          element = SUIT_MAPPINGS[suit.to_sym][:element]
          base = case element
                 when :fire then %w[passion energy action will]
                 when :water then %w[emotion feeling intuition connection]
                 when :air then %w[thought intellect communication conflict]
                 when :earth then %w[material practical resources stability]
                 end
          rank_kw = case rank_name
                    when 'Ace'    then %w[new beginning opportunity potential]
                    when 'Two'    then %w[choice balance duality partnership]
                    when 'Three'  then %w[growth expansion collaboration creation]
                    when 'Four'   then %w[stability foundation structure pause]
                    when 'Five'   then %w[conflict challenge change loss]
                    when 'Six'    then %w[harmony support generosity success]
                    when 'Seven'  then %w[reflection assessment strategy patience]
                    when 'Eight'  then %w[movement progress swiftness determination]
                    when 'Nine'   then %w[fulfillment accomplishment near-completion wisdom]
                    when 'Ten'    then %w[completion culmination burden harvest]
                    when 'Page'   then %w[beginner curiosity message opportunity youth]
                    when 'Knight' then %w[action quest adventure movement pursuit]
                    when 'Queen'  then %w[nurture compassion leadership embodying mastery]
                    when 'King'   then %w[mastery authority leadership control command]
                    end
          base + rank_kw
        end

        def default_minor_upright(suit, rank_name)
          el = SUIT_MAPPINGS[suit.to_sym][:element]
          theme = case el
                  when :fire then 'passionate energy and creative drive'
                  when :water then 'emotional depth and intuitive connection'
                  when :air then 'mental clarity and communicative action'
                  when :earth then 'practical manifestation and material growth'
                  end
          ["#{rank_name} energy expressing #{theme}", 'positive development in this suit\'s domain', 'constructive use of associated energies']
        end

        def default_minor_reversed(suit, rank_name)
          el = SUIT_MAPPINGS[suit.to_sym][:element]
          theme = case el
                  when :fire then 'scattered energy and blocked passion'
                  when :water then 'emotional turbulence and intuitive disconnection'
                  when :air then 'mental confusion and communication breakdown'
                  when :earth then 'material instability and practical setbacks'
                  end
          ["#{rank_name} energy blocked or misdirected — #{theme}", 'challenges in this suit\'s domain', 'need for realignment with associated energies']
        end

        def default_minor_advice(suit, rank_name)
          el = SUIT_MAPPINGS[suit.to_sym][:element]
          action = case el
                   when :fire then 'channel your passion purposefully'
                   when :water then 'honor your emotional truth'
                   when :air then 'seek clarity and communicate honestly'
                   when :earth then 'ground yourself and build practically'
                   end
          ["As the #{rank_name}, #{action}", 'work with the energies of this card\'s suit', 'find the constructive expression of this card\'s position']
        end

        MINOR_ARCANA = SUITS.flat_map do |suit|
          MINOR_RANKS.each_with_index.map do |rank_name, idx|
            rank_num = idx + 1
            {
              seq: nil,
              name: "#{rank_name} of #{suit.capitalize}",
              rank: rank_num,
              suit: suit,
              keywords: default_minor_keywords(suit, rank_name),
              upright: default_minor_upright(suit, rank_name),
              reversed: default_minor_reversed(suit, rank_name),
              advice: default_minor_advice(suit, rank_name)
            }
          end
        end.freeze

        ALL_CARDS = (MAJOR_ARCANA + MINOR_ARCANA).freeze

        COURT_CARDS = MINOR_ARCANA.select { |c| %w[Page Knight Queen King].include?(MINOR_RANKS[c[:rank] - 1]) }.freeze

        INTERNAL_CHARACTERS = %w[The Fool The Magician The Hermit The Hanged Man].freeze
        EXTERNAL_CHARACTERS = %w[The High Priestess The Empress The Emperor The Hierophant].freeze

        OUTCOMES = %w[The Devil The Lovers Strength Justice Temperance Judgement The Chariot Wheel of Fortune Death The Tower The Star The Moon The Sun The World].freeze

        MAGICIANS_PATH = %i[the_magician the_high_priestess the_empress the_emperor the_hierophant the_lovers the_chariot].freeze
        HERMITS_PATH   = %i[the_hermit the_wheel_of_fortune justice the_hanged_man temperance death the_devil the_tower].freeze
        HEAVENLY_PATH  = %i[the_star the_moon the_sun judgement the_world].freeze

        MIND_ARCANA  = %i[the_magician the_high_priestess the_empress the_emperor the_hierophant the_lovers the_chariot].freeze
        SOUL_ARCANA  = %i[strength the_hermit the_wheel_of_fortune justice the_hanged_man temperance death].freeze
        BEING_ARCANA = %i[the_devil the_tower the_star the_moon the_sun judgement the_world].freeze

        MBTI_CORRELATIONS = [
          { name: 'King of Wands',     mb_type: 'ENTJ', enneagram: [3, 1],     signs: %w[leo cancer],
            description: 'Fiery and forceful in its leadership style, a creative thinker and problem-solver. A visionary who prefers long-range, big-picture goals. Voracious reader seeking fresh perspective.',
            careers: 'Attorney, corporate executive, business administrator, university professor.',
            compatibility: 'INFP, INTP' },
          { name: 'King of Cups',      mb_type: 'ENFJ', enneagram: [2, 6],     signs: %w[libra scorpio],
            description: 'Highly sensitive to the needs of others, sees it as its mission to help others achieve their fullest potential. Works behind the scenes, deflecting credit. Inspires intense loyalty.',
            careers: 'Psychologist, social worker, clergy, teacher, diplomat.',
            compatibility: 'INFP, INTP' },
          { name: 'King of Swords',    mb_type: 'ESTJ', enneagram: [1, 8],     signs: %w[capricorn aquarius],
            description: 'Practical and pragmatic, eschews idealism for matter-of-factness. A doer, decisive and highly results-oriented. More interested in justice than fairness.',
            careers: 'Police, judge, military, sciences, administration, sales.',
            compatibility: 'ISFP, ISTP' },
          { name: 'King of Pentacles', mb_type: 'ESFJ', enneagram: [2, 8],     signs: %w[aries taurus],
            description: 'Sociable to a fault, seeks the company of others. Shines in large groups, enjoys being the center of attention. A loyal friend seeking consensus and cooperation.',
            careers: 'Medicine, counseling, child care, teaching, cooking.',
            compatibility: 'ISFP, ISTP' },
          { name: 'Queen of Wands',    mb_type: 'INTJ', enneagram: [3, 4, 5],  signs: %w[pisces aries],
            description: 'Analytical and self-motivated, holds itself to the highest ethical and professional standards. Dogged in determination. Can tend toward perfectionism.',
            careers: 'Medicine, engineering, computer science, attorney.',
            compatibility: 'ENFP, ENTP' },
          { name: 'Queen of Cups',     mb_type: 'INFJ', enneagram: [2, 4],     signs: %w[gemini cancer],
            description: 'Extremely sensitive to the interdependence of all things. Intensely curious about hidden origins. Devotes itself to the improvement of others while requiring solitary introspection.',
            careers: 'Music and arts, alternative medicine, clergy, spiritualism.',
            compatibility: 'ENFP, ENTP' },
          { name: 'Queen of Swords',   mb_type: 'ISTJ', enneagram: [1, 6],     signs: %w[virgo libra],
            description: 'Pragmatic, practical, results-oriented, a natural organizer. Takes pride in bringing order from chaos. Demands loyalty. Will avoid conflict unless provoked.',
            careers: 'Attorney, military, business administration, consulting.',
            compatibility: 'ESFP, ESTP' },
          { name: 'Queen of Pentacles', mb_type: 'ISFJ', enneagram: [2, 6],    signs: %w[sagittarius capricorn],
            description: 'Caring and empathetic, an earth mother type. A loving caregiver and nurturer. Deep respect for traditional structures. Very emotional but introverted.',
            careers: 'Nursing, child care, social work, counseling, cooking.',
            compatibility: 'ESFP, ESTP' },
          { name: 'Knight of Wands',   mb_type: 'ENTP', enneagram: [7, 8],     signs: %w[scorpio sagittarius],
            description: 'A true visionary combining razor-sharp intellect with acute intuitive skills. A dynamic personality and skilled communicator. An idea person who can lose sight of real-world implications.',
            careers: 'Attorney, entrepreneur, sales and marketing, theater.',
            compatibility: 'INFJ, INTJ' },
          { name: 'Knight of Cups',    mb_type: 'ENFP', enneagram: [4],        signs: %w[aquarius pisces],
            description: 'An inspiring personality with keen intuition and limitless knowledge. Adept at encouraging others to open up. Deep-seated need to be liked.',
            careers: 'Politics, journalism, writing, arts and music.',
            compatibility: 'INFJ, INTJ' },
          { name: 'Knight of Swords',  mb_type: 'ESTP', enneagram: [5, 7],     signs: %w[taurus gemini],
            description: 'Animated by action and a natural risk-taker. A confident and energetic challenge-seeker. A gifted intellect with near-bottomless ambition. Sees himself as a crusader.',
            careers: 'Athletics, police, military, sales, emergency services.',
            compatibility: 'ISFJ, ISTJ' },
          { name: 'Knight of Pentacles', mb_type: 'ESFP', enneagram: [1, 3],   signs: %w[leo virgo],
            description: 'An aesthete and sensualist who loves the good life. A natural entertainer, gregarious and outgoing. Very much in touch with the feelings of others.',
            careers: 'Acting, creative arts and design, arts and music.',
            compatibility: 'ISFJ, ISTJ' },
          { name: 'Page of Wands',     mb_type: 'INTP', enneagram: [7],        signs: [],
            description: 'A thinker par excellence, a supremely gifted intellect that tends to look within. A natural introvert who can seem withdrawn and shy.',
            careers: 'Physics, mathematics, engineering, computer science, forensics.',
            compatibility: 'ENFJ, ENTJ' },
          { name: 'Page of Cups',      mb_type: 'INFP', enneagram: [2, 4, 9],  signs: [],
            description: 'Deeply idealistic and devoted to a higher cause. Sees the best in others. Relies on feeling and intuition. Can be a miracle worker who inspires great works.',
            careers: 'Counseling, social work, psychology, clergy, music and writing.',
            compatibility: 'ENFJ, ENTJ' },
          { name: 'Page of Swords',    mb_type: 'ISTP', enneagram: [5],        signs: [],
            description: 'An inquiring mind with a predilection for observation. More interested in watching people than interacting. Often called a mechanic for its practical interest.',
            careers: 'Police, forensics, mechanical trades, pilots, athletics.',
            compatibility: 'ESFJ, ESTJ' },
          { name: 'Page of Pentacles', mb_type: 'ISFP', enneagram: [6, 7, 9],  signs: [],
            description: 'An aesthete par excellence drawing inspiration from art, music, poetry and nature. Deeply emotional yet introspective. Free spirits needing personal space.',
            careers: 'Arts and music, industrial design, counseling, outdoor professions.',
            compatibility: 'ESFJ, ESTJ' }
        ].freeze

        ASTROLOGY_TAROT = [
          { sign: 'Aries',       major: 'The Emperor',       court: 'King of Wands',      minors: ['2 of Wands', '3 of Wands', '4 of Wands'] },
          { sign: 'Taurus',      major: 'Temperance',        court: 'Queen of Pentacles', minors: ['5 of Pentacles', '6 of Pentacles', '7 of Pentacles'] },
          { sign: 'Gemini',      major: 'The Star',          court: 'Knight of Swords',   minors: ['8 of Swords', '9 of Swords', '10 of Swords'] },
          { sign: 'Cancer',      major: 'The Empress',       court: 'King of Cups',       minors: ['2 of Cups', '3 of Cups', '4 of Cups'] },
          { sign: 'Leo',         major: 'Strength',          court: 'Queen of Wands',     minors: ['5 of Wands', '6 of Wands', '7 of Wands'] },
          { sign: 'Virgo',       major: 'The Hermit',        court: 'Knight of Pentacles', minors: ['8 of Pentacles', '9 of Pentacles', '10 of Pentacles'] },
          { sign: 'Libra',       major: 'Justice',           court: 'King of Swords',     minors: ['2 of Swords', '3 of Swords', '4 of Swords'] },
          { sign: 'Scorpio',     major: 'Death',             court: 'Queen of Cups',      minors: ['5 of Cups', '6 of Cups', '7 of Cups'] },
          { sign: 'Sagittarius', major: 'The Chariot',       court: 'Knight of Wands',    minors: ['8 of Wands', '9 of Wands', '10 of Wands'] },
          { sign: 'Capricorn',   major: 'The Devil',         court: 'King of Pentacles',  minors: ['2 of Pentacles', '3 of Pentacles', '4 of Pentacles'] },
          { sign: 'Aquarius',    major: 'The Hierophant',    court: 'Queen of Swords',    minors: ['5 of Swords', '6 of Swords', '7 of Swords'] },
          { sign: 'Pisces',      major: 'The High Priestess', court: 'Knight of Cups',    minors: ['8 of Cups', '9 of Cups', '10 of Cups'] }
        ].freeze

        def all_cards
          ALL_CARDS
        end

        def major_arcana
          MAJOR_ARCANA
        end

        def minor_arcana(suit = nil)
          return MINOR_ARCANA unless suit
          MINOR_ARCANA.select { |c| c[:suit] == suit.to_s }
        end

        def court_cards
          MINOR_ARCANA.select { |c| %w[Page Knight Queen King].include?(rank_name(c[:rank])) }
        end

        def ace_to_ten
          MINOR_ARCANA.select { |c| c[:rank].between?(1, 10) }
        end

        def find_by_name(name)
          ALL_CARDS.find { |c| c[:name].downcase == name.to_s.downcase }
        end

        def find_by_rank_suit(rank, suit)
          MINOR_ARCANA.find { |c| c[:rank] == rank.to_i && c[:suit] == suit.to_s }
        end

        def find_by_seq(seq)
          ALL_CARDS.find { |c| c[:seq] == seq.to_i }
        end

        def suit_mapping(suit)
          SUIT_MAPPINGS[suit.to_sym]
        end

        def rank_name(rank_num)
          MINOR_RANKS[rank_num - 1]
        end

        def internal_characters
          INTERNAL_CHARACTERS.map { |n| find_by_name(n) }
        end

        def external_characters
          EXTERNAL_CHARACTERS.map { |n| find_by_name(n) }
        end

        def character_cards
          internal_characters + external_characters
        end

        def outcomes
          OUTCOMES.map { |n| find_by_name(n) }
        end

        def mbti_for_card(card_name)
          MBTI_CORRELATIONS.find { |c| c[:name].downcase == card_name.to_s.downcase }
        end

        def astrology_for_sign(sign)
          ASTROLOGY_TAROT.find { |a| a[:sign].downcase == sign.to_s.downcase }
        end

        def storyline_cards
          {
            settings: ['The Tower', 'The Star', 'The Moon', 'The Sun', 'The World'],
            protagonists: ['The Fool', 'The Magician', 'The Empress', 'The Emperor'],
            antagonists: ['The Devil', 'The Hermit', 'The Hanged Man', 'Death'],
            fates: ['Wheel of Fortune', 'The Chariot', 'The Tower', 'Death'],
            qualities: ['Strength', 'Justice', 'Temperance', 'Judgement']
          }
        end

      end
    end
  end
end
