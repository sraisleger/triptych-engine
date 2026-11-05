module WritersRoom
  class StageChannel < ApplicationCable::Channel
    def subscribed
      stream_from "writers_room:stage:global"
    end

    def unsubscribed
    end
  end
end
