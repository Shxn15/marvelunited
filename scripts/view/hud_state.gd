class_name HudState
extends CanvasLayer
## Signals, widget references and layout constants of the match HUD. HudDisplay
## (hud_display.gd) shows the game with them, Hud (hud.gd) builds the widgets.


signal campaign_requested
signal restart_requested
signal menu_requested
signal save_requested
signal training_undo_requested
signal camera_preferences_changed(rotation: float, pan: float, dynamic: bool)

var rotation_multiplier := 1.0
var pan_multiplier := 1.0
var dynamic_camera := false
var story_bar: StorylineBar
var _chrome: Control
var _session: ReleaseSessionService

signal inspect_requested(index: int)

const CAMERA_SETTINGS_PATH := "user://camera_settings.cfg"
const HudText := preload("res://scripts/view/hud_text.gd")

signal park_changed(enabled: bool)
signal traffic_changed(enabled: bool)
## A WIP improvement was switched (WipSettings); key is empty for "all".
signal wip_changed(key: String)
## WIP hand preview: the actions a hovered hand card would allow (empty to clear).
signal hand_preview_changed(actions: Array)

const EndTurnGuard := preload("res://scripts/view/end_turn_guard.gd")
const TablePrefs := preload("res://scripts/view/settings/table_preferences.gd")
const PauseMenu := preload("res://scripts/view/pause/pause_menu.gd")
const EndScreen := preload("res://scripts/view/end/end_screen.gd")
const MenuConfirm := preload("res://scripts/view/menu/menu_confirm.gd")
## Set by main.gd: saves the match and returns {"ok": bool, "text": String}.
var save_handler := Callable()

var park_enabled := false
var traffic_enabled := true

const RIGHT_W := 428
const TOP_H := 92
const HAND_H := 320
const LOG_W := 460
const MISSION_ICONS := {
	"civilian": LocationView.TOKENS[Sym.CIVILIAN], "thug": LocationView.TOKENS[Sym.THUG],
	"threat": preload("res://assets/textures/tokens/threat.svg"),
	"train_hope": preload("res://assets/textures/actions/move.svg")
}
const MISSION_COLORS := {
	"civilian": Color("#5fc6ff"), "thug": Color("#ff6767"), "threat": Color("#d989ef"),
	"train_hope": Color("#ff6767")
}

var game: GameController
## Phones play (tv/couch.gd): the hand and the keys are on them, not here.
var couch := false
## The card a phone holds over the table. It flies from there when it is played.
var held_card: CardView
## The table is still being laid out (TableSetup): the first hero's hand is already on show,
## also when the villain begins.
var laying_out := false
## Training room drawer (only in training matches).
var training_room: TrainingRoom
var dock: ActionDock
var banner: TurnBanner
## Commander mode: the supporting cards and the Battle Plans, null in any other match.
var commander_view: CommanderView
## Super Villain mode: the villain's secret decisions and the cards against him, null in any other match.
var villain_desk: VillainDesk
var side_cards: SideCards
var crisis_stage: CrisisStage
var choice_stage: ChoiceStage
var _right: PanelContainer
var _summary: Button
var _counts: Array[Label] = []
var _settings_button: Button
var _plot: Label
var _end_actions: VBoxContainer
var end_bubble := EndTurnBubble.new()
var _decision: PanelContainer
var _hover_timer: Timer
var hand_view: HandView
var hand_swoosh: HandSwoosh
var villain_deck: DeckTray
var hero_decks: DeckTray
var bot_switch: BotSwitch
## Hero id -> the cards in that deck at the last look, to know which ones were drawn since.
var _decks := {}
var _root: Control
var _log_panel: PanelContainer
var _log: RichTextLabel
var log_view: LogView
var _log_button: Button
var _villain_info: RichTextLabel
var _health: HBoxContainer
var _hp_label: Label
var _missions_box: VBoxContainer
var _missions_title: Label
var _team: VBoxContainer
var _turn_info: RichTextLabel
var _prompt: Label
var _actions_box: VBoxContainer
const LocationInspector := preload("res://scripts/view/location_inspector.gd")
## LocationInspector, or LocationGlass with WipSettings.GLASS_WINDOWS: `present(game, location)`.
var _tooltip: PanelContainer
var _tooltip_text: RichTextLabel
var horsemen_view
var score_view
var sentinel_view
var six_view
var gauntlet_view
## End of match screen (end_screen.gd); hidden until the match is decided.
var _overlay: EndScreen
## A test in the training room shows the last hit without the end screen that follows it.
var end_screen_waits := false
## Coach of the interactive tutorial (tutorial_coach.gd), only in the tutorial.
var tutorial: Control
## In-game menu (pause_menu.gd) while it is open.
var pause_menu: Control
var _hover_index := -1
var _hover_is_threat := false
## ThreatPreview, or ThreatGlass with WipSettings.GLASS_WINDOWS: `present(card)`, `open()`.
var _threat_preview: PanelContainer
var discard_stage: DiscardStage
var turn_indicator: TurnIndicator
var flights: FlightLayer
var play_animator: PlayAnimator
const StoryExchange := preload("res://scripts/view/story_exchange.gd")
const Inspector := preload("res://scripts/view/card_inspector.gd")
const DecisionPanel := preload("res://scripts/view/decision_panel.gd")
var exchange: StoryExchange
var decision: DecisionPanel
var _preview_index := -1
var inspector: Inspector
