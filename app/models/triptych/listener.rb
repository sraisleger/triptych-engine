module Triptych
  class Listener < ApplicationRecord
    self.table_name = "triptych_listeners"

    DEFAULT_NAME = "default"
    DEFAULT_ROLE = "listener"

    validates :name, presence: true, uniqueness: true

    has_many :sessions, as: :listener, dependent: :nullify
    has_many :spreads, as: :listener, dependent: :nullify

    def self.default
      find_or_create_by!(name: DEFAULT_NAME) do |l|
        l.role = DEFAULT_ROLE
      end
    end

    def display_name
      name.humanize
    end
  end
end
