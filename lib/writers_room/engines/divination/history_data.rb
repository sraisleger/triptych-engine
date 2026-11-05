module WritersRoom
  module Engines
    module Divination
      module HistoryData
        extend self

        CENTURY_NAMES = %w[
          first second third fourth fifth sixth seventh eighth ninth tenth
          eleventh twelfth thirteenth fourteenth fifteenth sixteenth seventeenth eighteenth nineteenth
        ].freeze

        CENTURY_FILES = {
          'first'        => 'first_century.rb',
          'second'       => 'second_century.rb',
          'third'        => 'third_century.rb',
          'fourth'       => 'fourth_century.rb',
          'fifth'        => 'fifth_century.rb',
          'sixth'        => 'sixth_century.rb',
          'seventh'      => 'seventh_century.rb',
          'eighth'       => 'eighth_century.rb',
          'ninth'        => 'ninth_century.rb',
          'tenth'        => 'tenth_century.rb',
          'eleventh'     => 'eleventh_century.rb',
          'twelfth'      => 'twelfth_century.rb',
          'thirteenth'   => 'thirteenth_century.rb',
          'fourteenth'   => 'fourteenth_century.rb',
          'fifteenth'    => 'fifteenth_century.rb',
          'sixteenth'    => 'sixteenth_century.rb',
          'seventeenth'  => 'seventeenth_century.rb',
          'eighteenth'   => 'eighteenth_century.rb',
          'nineteenth'   => 'nineteenth_century.rb'
        }.freeze

        @loaded = false
        @events = nil

        def all_events
          load! unless @loaded
          @events
        end

        def events_in_range(year_range)
          all_events.select { |e| year_range.cover?(e[:year]) }
        end

        def events_for_year(year)
          all_events.select { |e| e[:year] == year }
        end

        def events_for_century(century_num)
          century_idx = century_num - 1
          return [] unless century_idx.between?(0, 18)
          name = CENTURY_NAMES[century_idx]
          load_century(name)
        end

        def event_count
          all_events.size
        end

        def year_range
          return nil if all_events.empty?
          min = all_events.map { |e| e[:year] }.min
          max = all_events.map { |e| e[:year] }.max
          (min..max)
        end

        def load!
          return if @loaded
          @events = []
          CENTURY_NAMES.each do |name|
            @events.concat(load_century(name))
          end
          @events.sort_by! { |e| e[:year] }
          @loaded = true
        end

        def reload!
          @loaded = false
          @events = nil
          load!
        end

        def load_century(name)
          file = CENTURY_FILES[name]
          return [] unless file

          path = File.expand_path("../../../../data/profilers_deconstructed/history/#{file}", __dir__)
          return [] unless File.exist?(path)

          begin
            source = File.read(path)
            events = parse_century_events(source, name)
            events
          rescue StandardError => e
            warn "Failed to load #{file}: #{e.message}"
            []
          end
        end

        def parse_century_events(source, century_name)
          events = []
          source.scan(/\[(\d{1,4}),\s*"([^"]+)"\]/).each do |match|
            year = match[0].to_i
            description = match[1]
            events << {
              year: year,
              description: description,
              century: century_name
            }
          end
          events
        end

        def century_summary(century_name)
          file = CENTURY_FILES[century_name]
          return nil unless file

          path = File.expand_path("../../../../data/profilers_deconstructed/history/#{file}", __dir__)
          return nil unless File.exist?(path)

          source = File.read(path)
          match = source.match(/def\s+summary\s*\n\s*%q\((.*?)\)\s*\n\s*end/m)
          match ? match[1].strip : nil
        end

        def loaded?
          @loaded
        end
      end
    end
  end
end
