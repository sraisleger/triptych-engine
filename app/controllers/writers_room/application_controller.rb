module WritersRoom
  class ApplicationController < ::ApplicationController
    layout "writers_room/application"

    helper WritersRoom::NavigationHelper
    helper WritersRoom::CharacterHelper

    before_action :set_current_account

    private

    def set_current_account
      @current_account = Current.account
    end
  end
end
