class CreateTriptychCatalog < ActiveRecord::Migration[7.2]
  def change
    create_table :triptych_works do |t|
      t.string  :slug, null: false, index: { unique: true }
      t.string  :title, null: false
      t.string  :archetype_key
      t.json    :tags, default: []
      t.timestamps
    end

    create_table :triptych_style_cohorts do |t|
      t.string  :slug, null: false, index: { unique: true }
      t.string  :name, null: false
      t.json    :descriptors, default: []
      t.timestamps
    end

    create_table :triptych_takes do |t|
      t.references :work,          null: false, foreign_key: { to_table: :triptych_works }
      t.references :style_cohort,  foreign_key: { to_table: :triptych_style_cohorts }
      t.string  :med_entry_id, index: true
      t.string  :suno_id, index: true
      t.string  :kind, null: false
      t.float   :duration_seconds
      t.float   :bpm
      t.string  :bpm_source
      t.string  :key_signature
      t.integer :beats_per_bar, default: 4
      t.float   :first_downbeat_offset
      t.string  :transient_map_path
      t.json    :tempo_groups, default: []
      t.string  :master_path
      t.string  :segment_status, default: "pending"
      t.json    :capabilities, default: {}
      t.timestamps
    end

    create_table :triptych_stems do |t|
      t.references :take, null: false, foreign_key: { to_table: :triptych_takes }
      t.string  :role, null: false
      t.string  :bus
      t.string  :file_path, null: false
      t.float   :duration_seconds
      t.float   :active_ratio
      t.json    :active_regions, default: []
      t.boolean :sparse, default: false
      t.float   :default_gain, default: 1.0
      t.timestamps
    end

    create_table :triptych_sections do |t|
      t.references :take, null: false, foreign_key: { to_table: :triptych_takes }
      t.integer :position, null: false
      t.string  :kind, null: false
      t.string  :label
      t.float   :start_time, null: false
      t.float   :end_time, null: false
      t.float   :energy
      t.float   :onset_density
      t.boolean :vocal_present, default: false
      t.float   :confidence
      t.string  :detector_version
      t.json    :fingerprint, default: {}
      t.timestamps
      t.index [:take_id, :position], unique: true
    end

    create_table :triptych_seams do |t|
      t.references :from_section, null: false, foreign_key: { to_table: :triptych_sections }
      t.references :to_section,   null: false, foreign_key: { to_table: :triptych_sections }
      t.string  :relation, null: false
      t.integer :offset_ms, default: 0
      t.float   :correlation
      t.float   :tempo_ratio, default: 1.0
      t.integer :key_distance
      t.float   :energy_delta
      t.string  :quantize, default: "section"
      t.integer :crossfade_ms, default: 320
      t.boolean :center_crossfade, default: true
      t.string  :bridge_strategy
      t.string  :bridge_path
      t.float   :score
      t.string  :grade
      t.integer :plays, default: 0
      t.integer :held, default: 0
      t.integer :bailed, default: 0
      t.float   :rating
      t.string  :scorer_version
      t.timestamps
      t.index [:from_section_id, :score]
      t.index [:from_section_id, :to_section_id, :relation], unique: true, name: "idx_seams_unique"
    end

    create_table :triptych_arrangements do |t|
      t.references :take, foreign_key: { to_table: :triptych_takes }
      t.string  :slug, null: false
      t.string  :name, null: false
      t.json    :gains, null: false, default: {}
      t.string  :origin, default: "preset"
      t.timestamps
    end

    create_table :triptych_sessions do |t|
      t.references :listener, polymorphic: true
      t.references :spread, foreign_key: { to_table: :triptych_spreads }
      t.string  :stream_mode, null: false, default: "masters"
      t.string  :state, default: "live"
      t.references :current_take, foreign_key: { to_table: :triptych_takes }
      t.integer :current_section_position
      t.float   :playhead
      t.json    :mixer_state, default: {}
      t.json    :deal_snapshot, default: []
      t.timestamps
    end

    create_table :triptych_cuts do |t|
      t.references :session, null: false, foreign_key: { to_table: :triptych_sessions }
      t.references :forked_from, foreign_key: { to_table: :triptych_cuts }
      t.string  :slug, null: false, index: { unique: true }
      t.string  :title
      t.float   :duration_seconds
      t.integer :seam_count, default: 0
      t.string  :render_state, default: "pending"
      t.string  :render_path
      t.string  :waveform_path
      t.boolean :promoted, default: false
      t.json    :edl, default: []
      t.timestamps
    end

    create_table :triptych_cut_events do |t|
      t.references :cut, null: false, foreign_key: { to_table: :triptych_cuts }
      t.integer :position, null: false
      t.string  :kind, null: false
      t.references :seam, foreign_key: { to_table: :triptych_seams }
      t.references :take, foreign_key: { to_table: :triptych_takes }
      t.integer :section_position
      t.float   :cut_time
      t.float   :source_in
      t.float   :source_out
      t.json    :payload, default: {}
      t.timestamps
      t.index [:cut_id, :position], unique: true
    end

    create_table :triptych_feedback_events do |t|
      t.references :session, null: false, foreign_key: { to_table: :triptych_sessions }
      t.references :seam, foreign_key: { to_table: :triptych_seams }
      t.references :take, foreign_key: { to_table: :triptych_takes }
      t.integer :section_position
      t.string  :kind, null: false
      t.float   :at_playhead
      t.json    :payload, default: {}
      t.timestamps
    end

    create_table :triptych_segments do |t|
      t.references :take, foreign_key: { to_table: :triptych_takes }
      t.string  :recipe_digest, null: false
      t.integer :sequence
      t.float   :start_time
      t.float   :duration
      t.string  :path, null: false
      t.integer :byte_size
      t.string  :state, default: "ready"
      t.datetime :last_used_at
      t.timestamps
      t.index :recipe_digest, unique: true
    end
  end
end
