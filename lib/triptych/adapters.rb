# frozen_string_literal: true

module Triptych
  # Explicit seam namespace isolating Triptych from sibling engines and VAMP
  # host services so Triptych can extract into a standalone Rails app later by
  # swapping adapter transports without touching domain or view code.
  module Adapters
  end
end
