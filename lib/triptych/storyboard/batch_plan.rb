# frozen_string_literal: true

module Triptych
  module Storyboard
    # Canary-first batch generation plan for a Board. State lives in
    # Board.data["batch_state"] — no new tables. A batch only unlocks once
    # the canary plate is ready AND its frame has been approved by the
    # operator, mirroring the radio-break review gate.
    class BatchPlan
      def initialize(board)
        @board = board
      end

      # Frames eligible for generation: non-retired frames whose active plate
      # is missing or a stub (uploaded/generated plates are never overwritten).
      def missing_frames
        @board.scenes.flat_map(&:frames).select do |frame|
          next false if frame.status == "retired"
          active = frame.active_plate
          active.nil? || active.frmt == "stub"
        end
      end

      def pending_plates
        Plate.active.pending.of_kind("generated").select do |plate|
          plate.frame&.scene&.board&.id == @board.id
        end
      end

      def status
        state = batch_state
        canary_plate = Plate.active.find_by(id: state["canary_plate_id"]) if state["canary_plate_id"]
        {
          missing: missing_frames.size,
          pending: pending_plates.size,
          canary_plate:,
          canary_state: canary_state(canary_plate),
          unlocked: unlocked?(canary_plate),
          launched_at: state["launched_at"]
        }
      end

      def launch_canary!
        frame = missing_frames.first
        raise Triptych::Error, "no missing frames — nothing to generate" unless frame

        GeneratePlateJob.perform_later(frame.id)
        merge_state!("canary_frame_id" => frame.id, "launched_at" => Time.current.iso8601)
        # The job creates the plate asynchronously; canary_plate_id is linked
        # on first status poll through reconcile_canary!
        frame
      end

      # Batches launch only after the operator approves the canary frame.
      def launch_batch!
        st = status
        raise Triptych::Error, "canary not approved yet — review the test plate first" unless st[:unlocked]

        frames = missing_frames
        frames.each { |frame| GeneratePlateJob.perform_later(frame.id) }
        merge_state!("batch_launched_at" => Time.current.iso8601, "batch_size" => frames.size)
        frames.size
      end

      # Called from the board view: link the plate created for the canary
      # frame into board state once it exists.
      def reconcile!
        state = batch_state
        if state["canary_frame_id"] && state["canary_plate_id"].blank?
          plate = Plate.active.of_kind("generated").where(parent_id: state["canary_frame_id"]).order(created_at: :desc).first
          merge_state!("canary_plate_id" => plate.id) if plate
        end
        status
      end

      private

      def canary_state(plate)
        return "not_started" unless batch_state["canary_frame_id"]
        return "generating" unless plate
        plate.status
      end

      def unlocked?(canary_plate)
        return false unless canary_plate&.ready?
        canary_plate.frame&.approved? == true
      end

      def batch_state
        @board.read_data("batch_state", {}) || {}
      end

      def merge_state!(attrs)
        @board.write_data("batch_state", batch_state.merge(attrs))
        @board.save!
      end
    end
  end
end
