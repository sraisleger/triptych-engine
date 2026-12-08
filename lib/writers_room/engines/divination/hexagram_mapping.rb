module WritersRoom
  module Engines
    module Divination
      module HexagramMapping
        extend self

        KING_WEN_TO_KING_WEN_OFFSET = 1

        def hexagram_for_year(year)
          seq = ((year % 64) + 1)
          IChingData.find_by_seq(seq)
        end

        def hexagram_for_date(dt)
          date = dt.respond_to?(:to_date) ? dt.to_date : Date.parse(dt.to_s)
          days_since_epoch = date.yday
          seq = ((days_since_epoch % 64) + 1)
          IChingData.find_by_seq(seq)
        end

        def hexagram_for_timewave_index(idx)
          seq = ((idx % 64) + 1)
          IChingData.find_by_seq(seq)
        end

        def hexagram_for_event(event)
          hexagram_for_year(event[:year])
        end

        def map_events_to_hexagrams(events)
          events.map do |e|
            hex = hexagram_for_event(e)
            e.merge(
              hexagram_seq: hex[:seq],
              hexagram_name: hex[:name],
              hexagram_signature: hex[:signature]
            )
          end
        end

        def timewave_to_hexagram_series(num_points = 64)
          (0...num_points).map do |i|
            hex = hexagram_for_timewave_index(i)
            {
              index: i,
              hexagram_seq: hex[:seq],
              hexagram_name: hex[:name],
              timewave_value: TimewaveData.total_for(i)
            }
          end
        end

        def novelty_hexagram_for_date(dt, zero_date: nil)
          novelty = TimewaveData.novelty_for_date(dt, zero_date: zero_date || TimewaveData::ZERO_POINT)
          return nil unless novelty
          hex = hexagram_for_timewave_index(novelty[:pos])
          {
            timewave_position: novelty[:pos],
            timewave_total: novelty[:total],
            hexagram_seq: hex[:seq],
            hexagram_name: hex[:name]
          }
        end
      end
    end
  end
end
