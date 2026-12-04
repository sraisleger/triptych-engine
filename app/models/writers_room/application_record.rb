module WritersRoom
  class ApplicationRecord < ActiveRecord::Base
    self.abstract_class = true
    # Uses the primary connection — writers_room tables live in the primary
    # database alongside accounts (the FK target) and the rest of the host.
  end
end
