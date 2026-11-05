module WritersRoom
  class ApplicationRecord < ActiveRecord::Base
    self.abstract_class = true

    connects_to database: { writing: :writers_room_db, reading: :writers_room_db }
  end
end
