class CreateWritersRoomStorySpecs < ActiveRecord::Migration[8.0]
  def change
    create_table :writers_room_story_specs do |t|
      t.references :project, null: false, foreign_key: { to_table: :writers_room_projects }
      t.string  :title, null: false
      t.text    :raw_content
      t.json    :parsed_sections,      default: {}
      t.json    :open_questions,       default: []
      t.json    :answered_questions,   default: []
      t.json    :conversation_history, default: []
      t.json    :generated_entities,   default: {}
      t.string  :status,               default: 'analyzing'
      t.integer :questions_total,      default: 0
      t.integer :questions_answered,   default: 0

      t.timestamps
    end

    add_index :writers_room_story_specs, :project_id
    add_index :writers_room_story_specs, :status
  end
end
