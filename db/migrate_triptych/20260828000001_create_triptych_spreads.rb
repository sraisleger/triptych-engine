class CreateTriptychSpreads < ActiveRecord::Migration[7.2]
  def change
    create_table :triptych_spreads do |t|
      t.references :listener, polymorphic: true, null: false
      t.string :anchor_card_name, null: false
      t.string :alignment, null: false
      t.string :template_name, null: false
      t.json :spread_data, null: false, default: {}
      t.json :axes, null: false, default: []
      t.json :pool_query, null: false, default: {}
      t.json :phase_mapping, null: false, default: {}
      t.datetime :drawn_at, null: false
      t.datetime :expires_at, null: false
      t.timestamps
    end

    add_index :triptych_spreads, [:listener_type, :listener_id]
    add_index :triptych_spreads, :drawn_at
    add_index :triptych_spreads, :expires_at

    create_table :triptych_spread_cards do |t|
      t.references :spread, null: false, foreign_key: { to_table: :triptych_spreads }
      t.integer :position, null: false
      t.string :phase, null: false
      t.string :card_name, null: false
      t.string :card_type, null: false
      t.string :suit
      t.boolean :reversed, default: false
      t.json :axis_data, null: false, default: {}
      t.json :phase_query, null: false, default: {}
      t.timestamps
    end

    add_index :triptych_spread_cards, [:spread_id, :position], unique: true
  end
end
