class CreateWritersRoomCharacterProfiles < ActiveRecord::Migration[8.0]
	def change
		create_table :writers_room_character_profiles do |t|
			t.references :character, null: false, index: false, foreign_key: { to_table: :writers_room_characters }
			t.references :personality_card, foreign_key: { to_table: :writers_room_personality_cards }
			t.string :arc_type
			t.float :arc_progress, default: 0.0
			t.json :core_traits, default: []
			t.json :subtext, default: {}
			t.json :constitution, default: {}
			t.json :psychological_state, default: {}
			t.json :activity_feed, default: []
			t.json :evolution_history, default: []
			t.json :arc_milestones, default: []

			t.timestamps
		end

		add_index :writers_room_character_profiles, :character_id, unique: true
	end
end
