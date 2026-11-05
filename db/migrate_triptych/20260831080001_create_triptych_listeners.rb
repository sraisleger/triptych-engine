class CreateTriptychListeners < ActiveRecord::Migration[8.1]
  def change
    create_table "triptych_listeners" do |t|
      t.string :name, null: false
      t.string :role, default: "listener"
      t.json :preferences, default: {}
      t.datetime :created_at, null: false
      t.datetime :updated_at, null: false
    end

    add_index :triptych_listeners, :name, unique: true

    # Seed default listener
    reversible do |dir|
      dir.up do
        execute "INSERT INTO triptych_listeners (name, role, preferences, created_at, updated_at) VALUES ('default', 'listener', '{}', '#{Time.current}', '#{Time.current}')"
      end
    end
  end
end
