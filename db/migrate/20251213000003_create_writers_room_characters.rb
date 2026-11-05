class CreateWritersRoomCharacters < ActiveRecord::Migration[8.0]
	def change
		create_table :writers_room_characters do |t|
			t.references :project, null: false, foreign_key: { to_table: :writers_room_projects }
			t.string :name, null: false
			t.text :description
			t.string :archetype
			t.json :personality, default: {}
			t.json :llm_config, default: {}
			t.string :voice_style
			t.text :system_prompt

			t.timestamps
		end

		add_index :writers_room_characters, [:project_id, :name]
	end
end
