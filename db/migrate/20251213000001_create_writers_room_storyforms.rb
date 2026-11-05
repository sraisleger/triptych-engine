class CreateWritersRoomStoryforms < ActiveRecord::Migration[8.0]
	def change
		create_table :writers_room_storyforms do |t|
			t.references :account, null: false, foreign_key: true
			t.string :name, null: false
			t.text :description
			t.json :dynamics, default: {}
			t.json :structure, default: {}
			t.json :illustration, default: {}
			t.string :status, default: 'draft'

			t.timestamps
		end

		add_index :writers_room_storyforms, [:account_id, :created_at]
		add_index :writers_room_storyforms, :status
	end
end
