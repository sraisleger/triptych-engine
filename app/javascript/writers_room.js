import WrDropzoneController from "writers_room/controllers/wr_dropzone_controller"
import WrSpecChatController from "writers_room/controllers/wr_spec_chat_controller"
import WrCollapsibleController from "writers_room/controllers/wr_collapsible_controller"
import WrTabsController from "writers_room/controllers/wr_tabs_controller"
import WrStageController from "writers_room/controllers/wr_stage_controller"
import WrReplayController from "writers_room/controllers/wr_replay_controller"
import WrDirectableController from "writers_room/controllers/wr_directable_controller"
import WrPhaseClockController from "writers_room/controllers/wr_phase_clock_controller"
import WrSubtextToggleController from "writers_room/controllers/wr_subtext_toggle_controller"
import WrGlobalStageController from "writers_room/controllers/wr_global_stage_controller"
import WrVitalsController from "writers_room/controllers/wr_vitals_controller"

export function registerWritersRoomControllers(application) {
  application.register("wr-dropzone", WrDropzoneController)
  application.register("wr-spec-chat", WrSpecChatController)
  application.register("wr-collapsible", WrCollapsibleController)
  application.register("wr-tabs", WrTabsController)
  application.register("wr-stage", WrStageController)
  application.register("wr-replay", WrReplayController)
  application.register("wr-directable", WrDirectableController)
  application.register("wr-phase-clock", WrPhaseClockController)
  application.register("wr-subtext-toggle", WrSubtextToggleController)
  application.register("wr-global-stage", WrGlobalStageController)
  application.register("wr-vitals", WrVitalsController)
}
