# Pin npm packages by running ./bin/importmap

pin "writers_room", to: "writers_room.js"

# Stimulus controllers
pin "writers_room/controllers/wr_dropzone_controller", to: "writers_room/controllers/wr_dropzone_controller.js"
pin "writers_room/controllers/wr_spec_chat_controller", to: "writers_room/controllers/wr_spec_chat_controller.js"
pin "writers_room/controllers/wr_collapsible_controller", to: "writers_room/controllers/wr_collapsible_controller.js"
pin "writers_room/controllers/wr_tabs_controller", to: "writers_room/controllers/wr_tabs_controller.js"
pin "writers_room/controllers/wr_stage_controller", to: "writers_room/controllers/wr_stage_controller.js"
pin "writers_room/controllers/wr_replay_controller", to: "writers_room/controllers/wr_replay_controller.js"
pin "writers_room/controllers/wr_directable_controller", to: "writers_room/controllers/wr_directable_controller.js"
pin "writers_room/controllers/wr_phase_clock_controller", to: "writers_room/controllers/wr_phase_clock_controller.js"
pin "writers_room/controllers/wr_subtext_toggle_controller", to: "writers_room/controllers/wr_subtext_toggle_controller.js"
pin "writers_room/controllers/wr_global_stage_controller", to: "writers_room/controllers/wr_global_stage_controller.js"
pin "writers_room/controllers/wr_vitals_controller", to: "writers_room/controllers/wr_vitals_controller.js"

# Triptych entry point
pin "triptych", to: "triptych/index.js"

# hls.js for HLS playback (non-Safari browsers)
pin "hls.js", to: "triptych/hls.min.js"

# Triptych Stimulus controllers
pin_all_from Triptych::Engine.root.join("app/javascript/triptych/controllers"),
  under: "triptych/controllers",
  to:    "triptych/controllers"
