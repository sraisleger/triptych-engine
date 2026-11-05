class AddWallReferenceToSessions < ActiveRecord::Migration[7.2]
  def change
    add_reference :triptych_sessions, :wall, foreign_key: false, index: true
    add_column :triptych_sessions, :wall_sequence_flow, :string
  end
end
