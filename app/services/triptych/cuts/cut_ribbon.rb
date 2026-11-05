module Triptych
  module Cuts
    class CutRibbon
      attr_reader :session, :result

      def initialize(session:)
        @session = session
        @result = nil
      end

      def call
        cut = session.cuts.first
        return { error: "no cut to finalize" } unless cut

        # Finalize the recorder
        recorder = Triptych::Cuts::Recorder.new(session: session)
        recorder.call
        recorder.finalize!

        # Update session state
        session.update!(state: "closed")

        # Enqueue export
        Triptych::CutsExportJob.perform_later(cut.id)

        @result = {
          cut_id: cut.id,
          slug: cut.slug,
          duration: cut.duration_seconds,
          seam_count: cut.seam_count,
          event_count: cut.cut_events.count,
          export_queued: true
        }
      rescue => e
        { error: e.message }
      end

      class << self
        def finalize(session)
          new(session:).call
        end
      end
    end
  end
end
