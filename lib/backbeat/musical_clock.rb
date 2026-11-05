module Backbeat
  # MusicalClock is an event-driven clock that ticks on musical boundaries
  # (section changes, beat markers) rather than wall time. It integrates with
  # the Triptych session lifecycle by receiving section-change events from
  # the BeaconsController and publishing ticks at :musical scale.
  #
  # Context payload includes:
  #   beat:, bar:, section:, section_kind:, bpm:, take_id:, session_id:
  #
  class MusicalClock < Subtext::Clocks::BaseClock
    def initialize(name: :musical, scale: :musical)
      super
      @running = false
      @last_section = nil
      @last_beat = nil
    end

    def start!
      @running = true
      self
    end

    def stop!
      @running = false
      self
    end

    # Fire a tick for a section boundary change.
    # Called by Backbeat::SessionBridge when a beacon reports a new section.
    def tick_section!(session:, section:, take:)
      return unless running?

      beat_times = extract_beat_times(take)
      beat_index = beat_times.index { |b| b >= section.start_time } || 0
      bar_index = beat_index / (take.beats_per_bar || 4)

      context = {
        section: section.position,
        section_kind: section.kind,
        section_start: section.start_time,
        section_end: section.end_time,
        beat: beat_index,
        bar: bar_index,
        bpm: take.bpm,
        energy: section.energy,
        vocal_present: section.vocal_present,
        take_id: take.id,
        session_id: session.id,
        boundary: :section
      }

      @last_section = section.position
      publish_tick!(context)
    end

    # Fire a tick for a beat-level event (finer granularity).
    def tick_beat!(session:, take:, playhead:)
      return unless running?

      beat_times = extract_beat_times(take)
      return if beat_times.empty?

      beat_index = beat_times.rindex { |b| b <= playhead } || 0
      return if beat_index == @last_beat

      bar_index = beat_index / (take.beats_per_bar || 4)
      section = find_section_at(take, playhead)

      context = {
        beat: beat_index,
        bar: bar_index,
        bpm: take.bpm,
        playhead: playhead,
        take_id: take.id,
        session_id: session.id,
        section: section&.position,
        section_kind: section&.kind,
        boundary: :beat
      }

      @last_beat = beat_index
      publish_tick!(context)
    end

    private

    def extract_beat_times(take)
      return [] unless take.respond_to?(:transient_map_path) && take.transient_map_path
      path = take.transient_map_path
      return [] unless File.exist?(path)
      data = JSON.parse(File.read(path))
      data["beat_times"] || []
    rescue StandardError
      []
    end

    def find_section_at(take, playhead)
      take.sections.ordered.find { |s| playhead >= s.start_time && playhead < s.end_time }
    end
  end
end
