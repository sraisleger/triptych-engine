class AddSettingsToWritersRoomScenes < ActiveRecord::Migration[8.0]
	def change
		add_column :writers_room_scenes, :settings, :json, default: {}
	end
end
