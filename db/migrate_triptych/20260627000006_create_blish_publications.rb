class CreateBlishPublications < ActiveRecord::Migration[8.0]
	def change
		create_table :blish_publications do |t|
			t.string :source_identifier, null: false
			t.string :namespace, null: false
			t.references :publishable, polymorphic: true
			t.json :metadata, default: {}
			t.datetime :published_at, null: false

			t.timestamps
		end

		add_index :blish_publications, [:namespace, :source_identifier]
		add_index :blish_publications, [:publishable_type, :publishable_id]
	end
end
