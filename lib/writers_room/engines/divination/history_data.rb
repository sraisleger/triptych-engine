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
          year = year.to_i
          all_events.select do |event|
            year.between?(event[:year], event[:year_end] || event[:year])
          end
        end

        # Fold a 0..383 timewave position into the available historical table.
        # This is an interpretive resonance map, not an anniversary lookup: it
        # gives modern dates a deterministic long-wave correspondence even
        # though the local century table ends in 1900.
        def resonant_events_for_position(position, limit: 3)
          return { anchor_year: nil, events: [] } if all_events.empty?

          anchor = resonance_anchor_year(position)
          ranked = all_events.map do |event|
            event.merge(resonance_distance: distance_from_year(anchor, event))
          end.sort_by do |event|
            [event[:resonance_distance], event[:year], event[:description].to_s]
          end
          near = ranked.select { |event| event[:resonance_distance] <= 24 }.first(limit)
          near = (near + ranked).uniq.first(limit) if near.size < limit

          { anchor_year: anchor, events: near }
        end

        def resonance_anchor_year(position)
          range = year_range
          return nil unless range

          normalized = (position.to_i % 384) / 383.0
          (range.first + ((range.last - range.first) * normalized)).round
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
          source.scan(/\[\s*(\d{1,4})(?:\s*\.\.\s*(\d{1,4}))?\s*,\s*"([^"]+)"\s*\]/).each do |match|
            year = match[0].to_i
            year_end = (match[1] || match[0]).to_i
            description = match[2].to_s.gsub(/\[\d+\]/, "").gsub(/\s+/, " ").strip
            events << {
              year: year,
              year_end: year_end,
              description: description,
              century: century_name
            }
          end
          events
        end

        def distance_from_year(year, event)
          start_year = event[:year].to_i
          end_year = (event[:year_end] || event[:year]).to_i
          return 0 if year.between?(start_year, end_year)
          return start_year - year if year < start_year

          year - end_year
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
