class CreateWritersRoomMemories < ActiveRecord::Migration[8.0]
	def change
		create_table :writers_room_memories do |t|
			t.string :type, null: false
			t.references :character_profile, null: false, foreign_key: { to_table: :writers_room_character_profiles }
			t.integer :source_id
			t.string :source_type
			t.references :parent_memory, foreign_key: { to_table: :writers_room_memories }
			t.text :content, null: false
			t.json :context, default: {}
			t.float :clarity, default: 1.0
			t.float :reinforcement, default: 0.0
			t.float :emotional_intensity, default: 0.0
			t.json :recall_triggers, default: []
			t.boolean :memorable, default: false
			t.datetime :formed_at, null: false
			t.datetime :last_recalled_at
			t.integer :recall_count, default: 0
			t.float :base_decay_rate, default: 0.01

			t.timestamps
		end

		add_index :writers_room_memories, :type
		add_index :writers_room_memories, :character_profile_id
		add_index :writers_room_memories, :parent_memory_id
		add_index :writers_room_memories, :memorable
		add_index :writers_room_memories, :formed_at
	end
end
