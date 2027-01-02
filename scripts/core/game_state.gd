class_name GameState
extends RefCounted
## State of one match and read-only queries on it (heroes, locations, villain, storyline,
## missions, crises, turn, pending choice, log). GameController (game_controller.gd)
## runs the match on top of this: setup, step queue, turn sequence, cues and rule delegates.

const VillainRules := preload("res://scripts/core/villain_rules.gd")
const VillainPlan := preload("res://scripts/core/villain_plan.gd")
const ActionRules := preload("res://scripts/core/action_rules.gd")

signal presentation(event: Dictionary)
signal changed
signal turn_started(actor_id: String, actor_name: String)
signal log_added(text: String)
signal game_ended(won: bool, reason: String)
signal villain_card_played(card: MasterPlanCard)
## The table is about to jump to another state (undo, training): what still runs along
## (ActionFlow) has to end first.
signal interrupted
## Every decision at the moment it is made: the entry of the journal, or {"undo": true}. An online
## match tells it to the other screens.
signal decided(entry: Dictionary)

enum Phase { SETUP, VILLAIN, HERO_PLAY, HERO_ACTIONS, GAME_OVER, SENTINEL }

var db: ContentDB
var effects: EffectLibrary
var rng := RandomNumberGenerator.new()
var scenario: Dictionary = {}
var heroes: Array = []      # HeroState, in Zugreihenfolge
var locations: Array = []   # LocationState, Index steigt im Uhrzeigersinn
var villain: VillainState
var villain_start: LocationState
var team_cards: Dictionary = {}  # team card id -> shared action tokens
var sentinels: SentinelProtocol
var six: SixEncounter
var riders: Variant
var prelude: Variant
## Commander solo mode: the supporting heroes, null in any other match.
var commander: CommanderMode = null
## Super Villain mode: the hand and the cards of the player who leads the villain, else null.
var super_villain: SuperVillain = null
var gauntlet := preload("res://scripts/core/gauntlet.gd").new()
var challenges := preload("res://scripts/core/match_challenges.gd").new()
var storyline: Array = []   # {"type": "hero"/"villain", "card": ..., "hero": HeroState}
var missions: Array = []    # {"id","name","counter","slots","progress","complete"}
var missions_completed := 0
var crisis_tokens: Dictionary = {}
var villain_interval := 3
var villain_delay := 0
## 1: the heroes take turns clockwise, -1: counter-clockwise (Interfering with History).
var turn_direction := 1
var skip_villain_move := false
## The hero who chooses where the villain goes with the next plan, whatever its card says (Misleading).
var misleader: HeroState = null
var skip_next_plan := false
var plan_luck_hero: HeroState
## Names of the hero specials behind the flags above, for texts in the shared rule
## code (e.g. {"skip_next_plan": "Avatar of Life"}); set by the hero's rule file.
var effect_titles: Dictionary = {}
var next_spawn_guard: HeroState
var plan_spawn_guard: HeroState
## A location the next master plan cannot add civilians or thugs to (-1 = none),
## chosen when the special is played; plan_spawn_block holds it while that plan resolves.
var next_spawn_block := -1
## Location of the effect being resolved (EffectLibrary.execute), -1 outside effects:
## where damage it deals comes from (e.g. "damage dealt from adjacent Locations").
var effect_location := -1
## The threat card behind that effect, null for anything else.
var effect_threat: ThreatCard = null
## Target tokens on villains (Spider-Man Noir): {VillainState, SixEncounter.Member or companion: count}.
var target_tokens := {}
## Ids of heroes who have left this match for good (HeroReplacement).
var removed_heroes: Array = []
## The plan that lies face up on top of the deck (Las Vegas), as long as it is the top one.
var open_plan: MasterPlanCard = null
## Villains and henchmen (ThreatCard) whose BAM! the next villain turn skips (Stunned).
var stunned: Array = []
## Heroes whose next card another hero chooses: {target HeroState: chooser HeroState}.
var forced_pick: Dictionary = {}
## Heroes who ignore the direct effects of the next villain BAM! that would affect them;
## bam_shield_active while such a BAM! resolves, bam_shield_used who were spared by it.
var bam_shields: Array = []
var bam_shield_active := false
var bam_shield_used: Array = []
var plan_spawn_block := -1
var next_psionic_field := false
var next_bam_cancel := false
var plan_bam_cancel := false
var plan_psionic_field := false
var psionic_protected: Array = []
var villain_damageable := false
var hero_cards_since_villain := 0
var current_hero := 0
var phase: Phase = Phase.SETUP

## Aktueller Heldenzug: {"hero", "card", "pool": {symbol: anzahl}, "special_used"}
var turn: Dictionary = {}

## Offene Entscheidung: {"kind","prompt","options":[{"label","value",...}],"callback","chooser"}
var pending: Dictionary = {}
## A live table lets the player inspect even a single eligible swap target.
## Replays resolve forced picks automatically and never record an extra choice.
var confirm_story_swap := false
var log_lines: Array = []
var initial_seed := 0
var journal: Array = []
## True once the match continued from a saved state instead of its journal (the
## journal no longer replays to this table, so it is not offered as a replay).
var journal_stale := false
## Set by training commands that change which heroes, locations or villain the
## board shows; the view then rebuilds the table by replaying the journal.
var training_rebuild := false
## Training room switches: villain turns run as in a normal match, and one hero
## takes every turn (-1 = normal order).
var training_villain_turns := false
var training_loop_hero := -1
var game_over := false
var rescued_total := 0
var defeated_total := 0
var elapsed_before_ms := 0
var match_started_ms := 0


func elapsed_ms() -> int:
	return elapsed_before_ms + maxi(0,Time.get_ticks_msec()-match_started_ms)


var won := false
var game_over_reason := ""
var paced := false
var rapid_attack_slots: Array[int] = []
var _rapid_attack_hero := -1
var _rapid_attack_location := -1
var _rapid_attack_window := false
var _rapid_removed_slot := -1
var waiting := false
## WIP actions without waiting (ActionFlow): set by the view, off for bots and replays.
## `flow_open` while the view still shows results of earlier actions.
var flowing := false
var flow_open := false
var _queue: Array = []
var _staging: Array = []
var _in_step := false
var _processing := false
var _collecting_placements := false
## A step has had something to show since VillainBehaviour.check_plot() was asked.
var _shown := false
var _placement_cues: Array[Dictionary] = []
## WIP undo inside the own turn (TurnUndo); set by the view, off for bots and replays.
var undo_enabled := false
## Watching a recorded match (replay viewer): players cannot act; only
## GameController.replay_entry() advances the match.
var spectator := false
var _replaying := false
## The heroes the bot plays, by index (BotDriver). Who plays is up to the people at the table and
## no part of the match: no save, snapshot or journal knows it.
var bot_heroes: Array = []
## Its decisions while it played every hero; see played_by_bot().
var bot_moves := 0
## Online: the heroes played at another screen, {index: name of the player}, and the name of the
## one who answers there what is asked between the turns ("" = this screen). Like bot_heroes no
## part of the match.
var away_heroes := {}
var away_questions := ""
var undo_stack: Array = []
## WIP match summary bookkeeping (MatchStats): {hero index: {"damage", "ko"}}.
var stats: Dictionary = {}
var score: Dictionary = {}
var chaos := preload("res://scripts/core/chaos_deck.gd").new()
var next_resistance: Array = []
var plan_resistance: Array = []
var resolving_special := false


func protected_from_plan(h: HeroState) -> bool:
	return resolving_special and h in plan_resistance


func points() -> int:
	if score.is_empty():
		return 0
	return rescued_total + defeated_total + 5 * int(score.clears) + 5 * int(score.jackpots) - 10 * int(score.eliminated)


func score_rank() -> String:
	var total := points()
	if total >= 50:
		return "BETRÜGER"
	if total >= 40:
		return "LEGEN… DÄR!"
	if total >= 25:
		return "GROSSER HELD"
	if total >= 10:
		return "STRASSENNIVEAU"
	if total >= 0:
		return "TEILNAHMEURKUNDE"
	return "EPISCHER FEHLSCHLAG"



func _shuffle(arr: Array) -> void:
	for i in range(arr.size() - 1, 0, -1):
		var j := rng.randi_range(0, i)
		var tmp = arr[i]
		arr[i] = arr[j]
		arr[j] = tmp


func is_busy() -> bool:
	return waiting or not pending.is_empty() or not _queue.is_empty() or game_over


func active_hero() -> HeroState:
	return heroes[current_hero] if current_hero < heroes.size() else null


func bot_plays_all() -> bool:
	return not heroes.is_empty() and heroes.all(func(h: HeroState) -> bool: return h.eliminated or h.index in bot_heroes)


## The hero who decides next: the one a question names, else the one whose turn it is. Null
## between the turns.
func decider() -> HeroState:
	var hero: HeroState = pending.get("chooser")
	return active_hero() if hero == null and phase in [Phase.HERO_PLAY, Phase.HERO_ACTIONS] else hero


## Whether the bot has the next decision. Between the turns the people answer a question as long
## as one of them plays.
func bot_decides() -> bool:
	if bot_heroes.is_empty() or game_over or spectator or pending.get("side", "") == "villain":
		return false
	var hero := decider()
	return hero.index in bot_heroes if hero != null else not pending.is_empty() and bot_plays_all()


## Who has the next decision at another screen (online), "" if it is made at this one.
func away_player() -> String:
	if game_over or spectator or (away_heroes.is_empty() and away_questions.is_empty()):
		return ""
	var hero := decider()
	return away_heroes.get(hero.index, "") if hero != null else "" if pending.is_empty() else away_questions


## The next decision is up to the bot or to a player at another screen.
func others_decide() -> bool:
	return bot_decides() or not away_player().is_empty()


## Nobody can act by hand: a recorded match is on show or somebody else has the next decision.
func locked() -> bool:
	return spectator or others_decide()


## The same for a decision that comes in now: whoever has the say acts in GameController.unlocked().
func refuses() -> bool:
	return locked() and not _replaying


## The bot alone has played the greater part of this match, so it does not count for the career.
func played_by_bot() -> bool:
	return bot_moves * 2 > journal.size()


func neighbors(i: int) -> Array:
	var n := locations.size()
	return [VillainPlan.wrap_location(i - 1, n), VillainPlan.wrap_location(i + 1, n)]


func is_adjacent(a: int, b: int) -> bool:
	return neighbors(a).has(b)


func effective_villain_interval() -> int:
	return villain_interval + villain_delay


func villain_at(index: int) -> bool:
	if six:
		return not six.at(index).is_empty()
	return villain.in_play and villain.location == index or not companions_at(index).is_empty()


## The villain's further figures (VillainCompanion) still standing at `index`.
func companions_at(index: int) -> Array:
	return villain.behaviour.companions(self).filter(func(c: VillainCompanion) -> bool: return c.location == index and c.health > 0)


func hunting() -> bool:
	return sentinels != null and sentinels.challenge == 0 and not villain.in_play


## Basic attacks and board placement include hunters. Villain-specific effects
## deliberately use companions_at instead.
func board_companions() -> Array:
	var figures := villain.behaviour.companions(self)
	return figures + sentinels.units if sentinels else figures


func figures_at(index: int) -> Array:
	return board_companions().filter(func(c: VillainCompanion) -> bool: return c.location == index and c.health > 0)


func can_damage_companion(c: VillainCompanion) -> bool:
	if sentinels and c in sentinels.units:
		return c.health > 0 and sentinels.vulnerable(self)
	return c.health > 0 and VillainPlan.can_take_damage(villain_damageable, villain, locations, crisis_tokens) \
		and villain.behaviour.companion_damageable(self, c)


func can_damage_villain() -> bool:
	if villain.behaviour.blocks_damage(self):
		return false
	return VillainPlan.can_take_damage(villain_damageable, villain, locations, crisis_tokens) \
		and (villain.health > 1 or not has_threat_rule("no_win"))


## Special effects on hero cards count as blank: on the active hero's tile ("blank_specials",
## checked when the card is played) or by a villain rule (also lasting storyline effects).
func specials_blank(hero: HeroState = null) -> bool:
	var h := hero if hero != null else active_hero()
	if villain.behaviour.blocks_specials(self, h) or (h != null and (h.specials_blanked or h.specials_blanked_turn)):
		return true
	return h != null and phase in [Phase.HERO_PLAY, Phase.HERO_ACTIONS] and h == active_hero() \
		and locations[h.location].has_passive("blank_specials")


## How many heroes the numbers of the villain are read for.
func team_count() -> int:
	return CommanderMode.TEAM if commander != null else heroes.size()


## Whoever "another hero" on a card may be: in the Commander mode that is the main hero.
func other_heroes(h: HeroState) -> Array:
	return heroes.filter(func(other: HeroState) -> bool: return (other != h or commander != null) and not other.ko)


## Whether what holds as long as this card lies face up holds for `h`: his own card, or in the
## Commander mode one of a supporting hero.
func in_force(entry: Dictionary, h: HeroState) -> bool:
	return entry.get("hero") == h or (commander != null and entry.has("helper") and h == heroes[0])


## Active, face-up effects owned by this hero (including a card just played).
func ongoing(h: HeroState, op: String) -> Dictionary:
	if specials_blank(h):
		return {}
	for entry: Dictionary in storyline:
		if in_force(entry, h) and not entry.get("facedown", false):
			for effect: Dictionary in entry.card.special_effects:
				if effect.op == op:
					return effect
	return {}


func has_threat_rule(rule: String) -> bool:
	return locations.any(func(l): return l.has_passive(rule))


func henchmen_at(loc: LocationState) -> Array:
	if riders:
		return riders.at(loc.index)
	return [loc.threat] if loc.has_active_threat() and loc.threat.henchman else []


## Nobody clears the active threat at `loc` now, whatever the effect.
func threat_kept(loc: LocationState) -> bool:
	return villain.behaviour.protects_threats(self) or (loc.has_active_threat() and villain.behaviour.keeps_threat(self, loc.threat))


func can_hit_henchman(loc: LocationState) -> bool:
	if riders or not loc.has_active_threat() or not loc.threat.henchman or has_threat_rule("protect_henchmen") or villain.behaviour.shields_henchman(self, loc.threat):
		return false
	var required := loc.threat.required_mission
	return required.is_empty() or missions.any(func(m): return m.counter == required and m.complete)


func previous_hero_entry(before_index: int) -> Dictionary:
	return ActionRules.previous_hero_entry(storyline, before_index)


func heroes_at(loc_index: int) -> Array:
	return ActionRules.heroes_at(heroes, loc_index)


func log_msg(text: String) -> void:
	log_lines.append(text)
	log_added.emit(text)


## S.H.I.E.L.D. solo mode (solo_mode.gd): shared deck, hand and tokens of three heroes.
## Chosen among the challenges ("solo"); scenario.solo is the direct switch for tests.
func solo_mode() -> bool:
	return bool(scenario.get("solo", false)) or bool(scenario.get("challenges", {}).get("solo", false))


## Interactive tutorial: a training match guided by data/tutorial.json.
func tutorial_mode() -> bool:
	return bool(scenario.get("tutorial", false))


func training_mode() -> bool:
	return bool(scenario.get("training", false))
