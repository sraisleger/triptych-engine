class CreateTriptychSongReadings < ActiveRecord::Migration[7.2]
  def change
    create_table :triptych_song_readings do |t|
      t.integer :position, null: false
      t.string :title, null: false
      t.references :work, foreign_key: { to_table: :triptych_works }
      t.integer :hexagram_number, null: false
      t.string :hexagram_name, null: false
      t.json :cards, null: false, default: []
      t.text :prose, null: false
      t.timestamps
    end

    add_index :triptych_song_readings, :position, unique: true
  end
end
