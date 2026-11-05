module Triptych
  class BeaconsController < ApplicationController
    skip_forgery_protection only: :create

    def create
      session = Triptych::Session.find(params[:id])
      playhead = params[:playhead].to_f
      section_position = params[:section_position]&.to_i
      playing = params[:playing] != false

      # Monotonic: ignore beacons that go backwards unless a seek is flagged
      last_playhead = session.playhead.to_f
      if playhead < last_playhead && params[:seek] != true
        head :no_content and return
      end

      # Check if section changed
      section_changed = section_position && section_position != session.current_section_position

      # Update session state
      session.update!(
        playhead: playhead,
        current_section_position: section_position || session.current_section_position
      )

      # Record implicit feedback if we have a last seam event
      if section_changed
        cut = session.cuts.first
        if cut
          last_seam = cut.cut_events.where(kind: "seam").order(:position).last
          if last_seam && last_seam.seam
            recorder = Triptych::Cuts::Recorder.new(session: session)
            recorder.call
            recorder.evaluate_implicit_feedback(playhead, last_seam)
          end
        end

        # Fire Backbeat musical clock tick on section change
        if defined?(Backbeat)
          begin
            take = session.current_take
            if take && section_position
              section = take.sections.ordered.where(position: section_position).first
              if section
                bridge = Backbeat::SessionBridge.for(session)
                bridge.on_section_change(section: section, take: take)
              end
            end
          rescue => e
            Rails.logger.warn "[Triptych::BeaconsController] Backbeat section change failed: #{e.class}: #{e.message}"
          end
        end

        # Broadcast phase change to WR (spec §9.3)
        Triptych::Phases::PhaseBroadcaster.broadcast(session)

        # Compute new phase for the frontend
        new_phase = Triptych::Phases::SessionPhase.new(session: session).current_phase

        # Recompute the deal
        candidates = Triptych::Recommend::Dealer.deal(session)
        deal_html = Triptych::Panel::Deal.new(candidates: candidates, session: session).render_in(view_context)

        # Re-render the Now panel with updated section info
        take = session.current_take
        now_html = Triptych::Panel::Now.new(session: session, take: take).render_in(view_context)

        # Broadcast via Turbo Stream
        broadcast = turbo_stream.replace("triptych-deal", html: deal_html)
        broadcast += turbo_stream.replace("triptych-now", html: now_html)
        render turbo_stream: broadcast, status: :ok,
          headers: { "X-Triptych-Phase" => new_phase.to_s,
                     "X-Triptych-Section-Position" => section_position.to_s }
      else
        head :no_content
      end
    end
  end
end
