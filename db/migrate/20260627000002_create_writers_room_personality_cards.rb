class CreateWritersRoomPersonalityCards < ActiveRecord::Migration[8.0]
	def change
		create_table :writers_room_personality_cards do |t|
			t.references :account, null: true, foreign_key: false # soft id — host has no accounts table (LFB-351)
			t.string :name, null: false
			t.string :archetype
			t.boolean :template, default: false
			t.json :voice_profile, default: {}
			t.json :speech_patterns, default: []
			t.json :example_dialog, default: []
			t.json :personality_traits, default: {}
			t.json :consistency_rules, default: {}
			t.json :background_influences, default: []
			t.json :quirks, default: []

			t.timestamps
		end

		add_index :writers_room_personality_cards, :archetype
		add_index :writers_room_personality_cards, :template
	end
end
