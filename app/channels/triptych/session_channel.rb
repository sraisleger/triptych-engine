module Triptych
  class SessionChannel < ActionCable::Channel::Base
    def subscribed
      session = Triptych::Session.find_by(id: params[:id])
      if session
        stream_for session
      else
        reject
      end
    end

    def unsubscribed
      # Cleanup if needed
    end

    def receive(data)
      # Handle incoming data from client if needed
    end
  end
end
