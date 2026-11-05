module WritersRoom
  module Engines
    module Divination
      module CycleData
        extend self

        STANDARD_DAY = 86400

        def standard_day
          STANDARD_DAY
        end

        def standard_year
          365.0 * standard_day
        end

        def averaged_year
          365.24 * standard_day
        end

        # Solar cycles
        def earth_sidereal_year
          365.2564 * standard_day
        end

        def earth_anomalistic_year
          365.259636 * standard_day
        end

        def earth_tropical_year
          365.24217 * standard_day
        end

        # Geometric cycles
        def degree_day
          (standard_day * 365) / 360.0
        end

        def quarter_day
          degree_day / 4.0
        end

        def octal_season
          standard_year / 8.0
        end

        def tropical_season
          octal_season * 2
        end

        def circular_degrees(degrees = 360)
          degrees
        end

        def circular_fifth
          circular_degrees / 5.0
        end

        def solar_cycle
          circular_degrees * circular_fifth * standard_year
        end

        def circular_sequence
          [360, 180, 120, 90, 72, 60, 45, 40, 30, 24, 20, 18, 15, 12, 10, 9, 8, 6, 5, 4, 3, 2, 1].reverse
        end

        def circular_irrationals
          [7, 11, 13, 16, 17, 19, 23, 25, 27, 29, 31]
        end

        # Calendar cycles
        def calendar_year
          365 * standard_day
        end

        def leap_year
          366 * standard_day
        end

        def fouryear
          3 * calendar_year + leap_year
        end

        # Earth cycles
        def sidereal_day
          25.38 * standard_day
        end

        def synodic_day
          26.24 * standard_day
        end

        def carrington_day
          27.275 * standard_day
        end

        # Platonic cycles
        def saros_cycle
          6585.3211
        end

        def platonic_season
          6480
        end

        def platonic_year
          platonic_season * 4
        end

        def galactic_season
          12960
        end

        def galactic_cycle
          galactic_season * 10
        end

        def cosmic_degree
          platonic_year / 360.0
        end

        # Astrological ages (macro cycles)
        ASTROLOGICAL_AGES = [
          { sign: 'Pisces',     micro: 'February 19 - March 20',    macro: 2160 },
          { sign: 'Aries',      micro: 'March 21 - April 19',       macro: 4320 },
          { sign: 'Taurus',     micro: 'April 20 - May 20',         macro: 6480 },
          { sign: 'Gemini',     micro: 'May 21 - June 20',          macro: 8460 },
          { sign: 'Cancer',     micro: 'June 21 - July 22',         macro: 10620 },
          { sign: 'Leo',        micro: 'July 23 - August 22',       macro: 12960 },
          { sign: 'Virgo',      micro: 'August 23 - September 22',  macro: 15120 },
          { sign: 'Libra',      micro: 'September 23 - October 22', macro: 17280 },
          { sign: 'Scorpio',    micro: 'October 23 - November 21',  macro: 19440 },
          { sign: 'Sagittarius',micro: 'November 22 - December 21', macro: 21600 },
          { sign: 'Capricorn',  micro: 'December 22 - January 19',  macro: 23760 },
          { sign: 'Aquarius',   micro: 'January 20 - February 18',  macro: 25920 }
        ].freeze

        # Economic cycles (Kondratiev waves)
        ECONOMIC_CYCLES = {
          kitchin: { name: 'Kitchin (inventory)',       range: (3..5),   unit: :years },
          juglar:  { name: 'Juglar (fixed investment)',  range: (7..11),  unit: :years },
          kuznets: { name: 'Kuznets (infrastructure)',   range: (15..25), unit: :years },
          kondratiev: { name: 'Kondratiev (long wave)',  range: (40..60), unit: :years }
        }.freeze

        MAJOR_FINANCIAL_EVENTS = [
          1525, 1637, 1666, 1698, 1720, 1743, 1769, 1789, 1814, 1837,
          1857, 1873, 1893, 1914, 1929, 1949, 1972, 1982, 1989, 1998,
          2001, 2008, 2020
        ].freeze

        # Scale definitions for CosmologicalClock
        SCALES = {
          macro:    { name: 'Macro (Platonic)',    duration_seconds: platonic_year * standard_day,  subdivisions: 12 },
          moderate: { name: 'Moderate (Annual)',   duration_seconds: standard_year,                  subdivisions: 365 },
          micro:    { name: 'Micro (Daily)',       duration_seconds: standard_day,                   subdivisions: 64 }
        }.freeze

        def scale_info(scale)
          SCALES[scale.to_sym]
        end

        def all_scales
          SCALES.keys
        end

        # Element correspondences across traditions
        ELEMENT_TRADITIONS = {
          greek:   %i[water earth fire air aether],
          vedic:   %i[water earth fire wind void],
          chinese: %i[water metal fire wind],
          tarot:   %i[cups pentacles wands swords],
          psych:   %i[subconscious conscious ego],
          sci:     %i[liquid solid plasma gas space]
        }.freeze

        def elements_for_tradition(tradition)
          ELEMENT_TRADITIONS[tradition.to_sym]
        end

        # Platonic solids
        PLATONIC_SOLIDS = [4, 6, 8, 12, 20].freeze

        # Lattice types
        LATTICES = %i[cubic hexagonal monoclinic orthorhombic rhombohedral tetragonal].freeze
      end
    end
  end
end
