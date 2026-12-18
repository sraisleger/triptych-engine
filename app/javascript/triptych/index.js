import { application } from "controllers/application"
import SpreadController from "triptych/controllers/spread_controller"
import TransportController from "triptych/controllers/transport_controller"
import SlotController from "triptych/controllers/slot_controller"
import BeaconController from "triptych/controllers/beacon_controller"
import MixerController from "triptych/controllers/mixer_controller"
import ModeController from "triptych/controllers/mode_controller"
import RibbonController from "triptych/controllers/ribbon_controller"
import TimelineController from "triptych/controllers/timeline_controller"
import StageController from "triptych/controllers/stage_controller"
import StyleStudioController from "triptych/controllers/style_studio_controller"
import PromptStudioController from "triptych/controllers/prompt_studio_controller"
import LyricStudioController from "triptych/controllers/lyric_studio_controller"
import ProductionController from "triptych/controllers/production_controller"
import StoryboardTimelineController from "triptych/controllers/storyboard_timeline_controller"
import AudioEditorController from "triptych/controllers/audio_editor_controller"
import TripStageController from "triptych/controllers/trip_stage_controller"
import StoryboardStageController from "triptych/controllers/storyboard_stage_controller"

application.register("triptych--spread", SpreadController)
application.register("triptych--transport", TransportController)
application.register("triptych--slot", SlotController)
application.register("triptych--beacon", BeaconController)
application.register("triptych--mixer", MixerController)
application.register("triptych--mode", ModeController)
application.register("triptych--ribbon", RibbonController)
application.register("triptych--timeline", TimelineController)
application.register("triptych--stage", StageController)
application.register("triptych--style-studio", StyleStudioController)
application.register("triptych--prompt-studio", PromptStudioController)
application.register("triptych--lyric-studio", LyricStudioController)
application.register("triptych--production", ProductionController)
application.register("triptych--storyboard-timeline", StoryboardTimelineController)
application.register("triptych--storyboard-stage", StoryboardStageController)
application.register("triptych--audio-editor", AudioEditorController)
application.register("triptych--trip-stage", TripStageController)
