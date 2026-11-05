class CreateSubtextEvents < ActiveRecord::Migration[7.2]
	def change
		create_table :subtext_events do |t|
			t.string  :aggregate_type,  null: false
			t.string  :aggregate_id,    null: false, index: true
			t.string  :event_type,      null: false, index: true
			t.string  :clock_source     # which clock triggered this event (nil = direct)
			t.json    :payload,         null: false, default: {}
			t.integer :sequence,        null: false, default: 0
			t.timestamps null: false
		end

		add_index :subtext_events, [:aggregate_id, :sequence]
		add_index :subtext_events, [:aggregate_type, :aggregate_id]
		add_index :subtext_events, :created_at
	end
end
 