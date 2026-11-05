class AddForeignKeysAndIndices < ActiveRecord::Migration[7.2]
  def change
    # Foreign keys (P1-4)
    add_foreign_key :triptych_sessions, :triptych_takes, column: :current_take_id
    add_foreign_key :triptych_sessions, :triptych_spreads, column: :spread_id
    add_foreign_key :triptych_segments, :triptych_takes, column: :take_id
    add_foreign_key :triptych_feedback_events, :triptych_sessions, column: :session_id
    add_foreign_key :triptych_feedback_events, :triptych_seams, column: :seam_id
    add_foreign_key :triptych_feedback_events, :triptych_takes, column: :take_id
    add_foreign_key :triptych_cut_events, :triptych_seams, column: :seam_id
    add_foreign_key :triptych_cut_events, :triptych_takes, column: :take_id

    # Indices (P1-5)
    add_index :triptych_seams, :grade
    add_index :triptych_segments, :state
    add_index :triptych_segments, :last_used_at
    add_index :triptych_feedback_events, :kind
  end
end
