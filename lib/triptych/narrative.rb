# frozen_string_literal: true

module Triptych
  # Consolidated narrative namespace (Decision D2 / D-AP-1).
  # Exposes the WritersRoom narrative, tarot, divination, character, and scene
  # modules directly under `Triptych::Narrative::*` while preserving backwards
  # compatibility for `WritersRoom::*` and `WR::*` callers.
  Narrative = ::WritersRoom
end
