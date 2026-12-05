class CreateWritersRoomProjects < ActiveRecord::Migration[8.0]
	def change
		create_table :writers_room_projects do |t|
			t.references :account, null: true, foreign_key: false # soft id — host has no accounts table (LFB-351)
			t.references :storyform, foreign_key: { to_table: :writers_room_storyforms }
			t.string :name, null: false
			t.text :description
			t.json :settings, default: {}
			t.string :status, default: 'active'

			t.timestamps
		end

		add_index :writers_room_projects, [:account_id, :created_at]
		add_index :writers_room_projects, :status
	end
end
