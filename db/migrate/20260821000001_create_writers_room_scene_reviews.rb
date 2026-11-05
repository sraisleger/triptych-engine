class CreateWritersRoomSceneReviews < ActiveRecord::Migration[7.2]
  def change
    create_table :writers_room_scene_reviews do |t|
      t.references :scene, null: false, foreign_key: { to_table: :writers_room_scenes }
      t.string :mode, null: false, default: 'review'
      t.json :result
      t.string :model_used
      t.timestamps
    end

    add_index :writers_room_scene_reviews, :scene_id
    add_index :writers_room_scene_reviews, :created_at
  end
end
