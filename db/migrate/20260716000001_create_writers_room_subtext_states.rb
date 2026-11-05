class CreateWritersRoomSubtextStates < ActiveRecord::Migration[8.0]
  def change
    create_table :writers_room_subtext_states do |t|
      t.references :project, null: false, foreign_key: { to_table: :writers_room_projects }
      t.references :character, null: false, foreign_key: { to_table: :writers_room_characters }
      t.json :dimension_state, null: false, default: {}
      t.json :effective_state, null: false, default: {}
      t.json :event_stream_cursor, null: false, default: {}
      t.string :subtext_agent_id, null: false
      t.boolean :active, null: false, default: true
      t.timestamps
    end
    add_index :writers_room_subtext_states, [:project_id, :character_id], unique: true
    add_index :writers_room_subtext_states, :subtext_agent_id, unique: true
  end
end
