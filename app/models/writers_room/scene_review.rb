module WritersRoom
  class SceneReview < ApplicationRecord
    belongs_to :scene

    validates :mode, inclusion: { in: %w[review edit] }
  end
end
