class AddSpliceLogToSessions < ActiveRecord::Migration[8.1]
  def change
    add_column :triptych_sessions, :splice_log, :json, default: []
  end
end
