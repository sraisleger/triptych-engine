module Subtext
  module Events
	class SubtextEvent < ActiveRecord::Base
	  self.table_name = "subtext_events"

	  if defined?(Rails)
		subtext_primary_config = ActiveRecord::Base.configurations.configs_for(env_name: Rails.env, name: "subtext_primary")
		establish_connection :subtext_primary if subtext_primary_config.present?
	  end

	  validates :aggregate_type, presence: true
	  validates :aggregate_id,   presence: true
	  validates :event_type,     presence: true
	  validates :payload,        presence: true

	  scope :for_aggregate, ->(id) { where(aggregate_id: id).order(:sequence, :created_at) }
	  scope :of_type,       ->(t)  { where(event_type: t) }
	  scope :since,         ->(ts) { where("created_at >= ?", ts) }
	  scope :from_clock,    ->(src) { where(clock_source: src) }
	end
  end
end
