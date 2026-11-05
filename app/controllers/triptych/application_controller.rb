module Triptych
  class ApplicationController < ActionController::Base
    if defined?(::Rails)
      include Rails.application.routes.url_helpers
    end
  end
end
