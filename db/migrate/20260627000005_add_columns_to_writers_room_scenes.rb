class AddColumnsToWritersRoomScenes < ActiveRecord::Migration[8.0]
	def change
		add_column :writers_room_scenes, :location, :string
		add_column :writers_room_scenes, :cost, :float, default: 0.0
		add_column :writers_room_scenes, :llm_calls, :integer, default: 0
		add_column :writers_room_scenes, :generated, :boolean, default: false
	end
end
