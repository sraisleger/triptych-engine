# frozen_string_literal: true

module Triptych
  # Namespace for the storyboard feature. Storage note: plate images live
  # under public/storyboard in real environments, but the test environment
  # writes to tmp/storyboard-test so test cleanup can never delete real
  # operator-generated plates (dev/test share the same public root).
  module Storyboard
    def self.storage_root
      if defined?(Rails) && Rails.env.test?
        "tmp/storyboard-test"
      else
        "public/storyboard"
      end
    end

    def self.storage_dir(realm, song_key)
      "#{storage_root}/#{realm}/#{song_key}"
    end
  end
end
