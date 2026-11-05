class CreateWritersRoomScenes < ActiveRecord::Migration[8.0]
	def change
		create_table :writers_room_scenes do |t|
			t.references :project, null: false, foreign_key: { to_table: :writers_room_projects }
			t.string :name, null: false
			t.text :description
			t.text :setup
			t.json :character_ids, default: []
			t.text :transcript
			t.string :status, default: 'draft'
			t.datetime :started_at
			t.datetime :completed_at

			t.timestamps
		end

		add_index :writers_room_scenes, [:project_id, :created_at]
		add_index :writers_room_scenes, :status
	end
end
