class AddMissingColumnsToWritersRoomMemories < ActiveRecord::Migration[8.0]
	def change
		add_column :writers_room_memories, :original_content, :text
		add_column :writers_room_memories, :negates_common_knowledge, :boolean, default: false
		add_column :writers_room_memories, :emotional_state_at_formation, :json, default: {}
	end
end
