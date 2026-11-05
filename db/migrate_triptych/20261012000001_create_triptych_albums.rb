class CreateTriptychAlbums < ActiveRecord::Migration[7.2]
  def change
    create_table :triptych_albums do |t|
      t.string :slug, null: false
      t.string :title, null: false
      t.string :state, null: false, default: "live"
      t.timestamps
    end
    add_index :triptych_albums, :slug, unique: true

    create_table :triptych_album_tracks do |t|
      t.references :album, null: false, foreign_key: { to_table: :triptych_albums }
      t.references :work, null: false, foreign_key: { to_table: :triptych_works }
      t.references :base_take, foreign_key: { to_table: :triptych_takes }
      t.integer :position, null: false
      t.timestamps
    end
    add_index :triptych_album_tracks, [:album_id, :position], unique: true

    create_table :triptych_album_variants do |t|
      t.references :album, null: false, foreign_key: { to_table: :triptych_albums }
      t.references :style_cohort, null: false, foreign_key: { to_table: :triptych_style_cohorts }
      t.string :key, null: false
      t.string :name, null: false
      t.timestamps
    end
    add_index :triptych_album_variants, [:album_id, :key], unique: true

    add_reference :triptych_sessions, :album, foreign_key: { to_table: :triptych_albums }
    add_reference :triptych_sessions, :album_variant, foreign_key: { to_table: :triptych_album_variants }
    add_column :triptych_sessions, :album_track_position, :integer
    add_column :triptych_sessions, :album_switch_log, :json
  end
end
