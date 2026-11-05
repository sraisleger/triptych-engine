class AddColumnsToWritersRoomCharacters < ActiveRecord::Migration[8.0]
	def change
		add_column :writers_room_characters, :directable_controls, :json, default: {}
		add_column :writers_room_characters, :directable_preset, :string
	end
end
