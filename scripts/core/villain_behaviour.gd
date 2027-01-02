class_name VillainBehaviour
extends RefCounted
## Villain-specific rules that need code. Numbers and switches live in
## data/villains/<id>.json; a villain whose mechanics need code gets
## scripts/core/villains/<id>.gd, which extends this class and overrides only the hooks
## it needs. Engine and view code call these hooks and never check a villain's id.

const FOLDER := "res://scripts/core/villains/"


static func for_villain(id: String) -> VillainBehaviour:
	var path := FOLDER + id + ".gd"
	if ResourceLoader.exists(path):
		return load(path).new()
	return VillainBehaviour.new()


## Remove any scenario-specific cards before shuffling the master plan.
func before_shuffle(_g: GameController) -> void:
	pass


func setup(_g: GameController, _threats: Array, _start: int) -> void:
	pass


## A hero was knocked out (after K.O. markers were counted). Return true when this
## villain's rule replaces the default BAM!.
func on_knock_out(_g: GameController, _hero: HeroState) -> bool:
	return false


## Crisis tokens a location actually receives; may change the location first.
func location_crisis_amount(_g: GameController, _loc: LocationState, amount: int) -> int:
	return amount


## Called after a location received crisis tokens.
func on_location_crisis(_g: GameController, _loc: LocationState) -> void:
	pass


## Return true when this villain replaces the end-of-turn effects of the hero's location.
func replaces_end_of_turn(_g: GameController, _hero: HeroState) -> bool:
	return false


## Called after hero cards in the storyline were turned face down.
func on_storyline_flipped(_g: GameController) -> void:
	pass


## A BAM! is due while the villain is off the board. Return true when handled here.
func bam_while_absent(_g: GameController) -> bool:
	return false


## Whether the HUD reserves a counter line below the villain's life.
func has_hud_counter() -> bool:
	return false


## Text of that counter line, e.g. "PLÄNE  2/6"; empty for none.
func hud_counter(_g: GameController) -> String:
	return ""


## Token counted on the 3D dashboard: {"token": Sym id or texture path, "count": int}.
func dashboard_counter(_g: GameController) -> Dictionary:
	return {}


## Local dashboard/card operation with data-provided key.
func effect(_g: GameController, _key: String, _ctx: Dictionary) -> void:
	pass


func blocks_damage(_g: GameController) -> bool:
	return false


func on_crisis_removed(_g: GameController, _loc: LocationState) -> void:
	pass


func crisis_target(_g: GameController, loc: LocationState) -> LocationState:
	return loc


func changes_ring() -> bool:
	return false


## Deck setup may schedule choices before the opening draw.
func prepare_hand(g: GameController, h: HeroState, count: int) -> void:
	h.draw_cards(count)


func on_mission(_g: GameController) -> void:
	pass


func protects_threats(_g: GameController) -> bool:
	return false


func blocked_location(_g: GameController) -> int:
	return -1


func heroic_damage() -> bool:
	return false


func start_plan() -> void:
	pass


func plan_returned(_g: GameController, _entry: Dictionary) -> void:
	pass


func on_clear(_g: GameController) -> void:
	pass


## The threat card `threat` was just cleared (before on_clear).
func on_threat_cleared(_g: GameController, _threat: ThreatCard) -> void:
	pass


## Destination of a master plan with "movement": "marked" (a token this villain
## tracks, e.g. a hunted hero or a protected person); -1 = stay.
func movement_target(_g: GameController, _card: MasterPlanCard) -> int:
	return -1


## The villain arrived after `distance` steps in `direction` from `origin`.
func on_villain_moved(_g: GameController, _origin: int, _distance: int, _direction: int) -> void:
	pass


## Start of a regular villain turn (not an extra plan), before the plan is drawn.
func on_villain_turn(_g: GameController) -> void:
	pass


## Special effects on the cards of `hero` count as blank (the played card and lasting
## ones); `hero` may be null when no hero is meant.
func blocks_specials(_g: GameController, _hero: HeroState) -> bool:
	return false


## The villain and its henchmen ignore the first damage of each hero turn.
func ignores_first_damage(_g: GameController) -> bool:
	return false


## The same for the villain's henchmen; they share the villain's protection by default.
func henchmen_ignore_first_damage(g: GameController) -> bool:
	return ignores_first_damage(g)


## Further BAM! lines resolved after the villain's own (villains defeated earlier in a
## campaign): [{"id", "name", "text", "effects"}] in order.
func inherited_bams(_g: GameController) -> Array:
	return []


## Heroes the villain's own BAM! rule is sure to hit, for BamHits (the view throws them back
## in one blow). Only villains whose BAM! damage is code need it; printed effects are read
## from the data.
func bam_targets(_g: GameController) -> Array:
	return []


## Damage to the villain goes elsewhere. Return true when handled here.
func redirect_villain_damage(_g: GameController, _amount: int) -> bool:
	return false


## A hero moved, for any reason.
func on_hero_moved(_g: GameController, _hero: HeroState, _origin: int, _destination: int) -> void:
	pass


## Markers the board shows: [{"location": index, "art": token name}] on a tile or
## [{"hero": index, "art": token name, "amount": optional label}] on a pawn (assets/textures/tokens/<art>.svg).
## With "name" and "text" the windows of the location explain it.
func board_markers(_g: GameController) -> Array:
	return []


## Missions the villain works on himself: [{"token": counter, "progress": n, "slots": n}], as in GameState.missions.
func own_missions() -> Array:
	return []


## What a Spider-Bot (LocationState.spider_bots) means in this match.
func spider_bot_text() -> String:
	return "Er liegt für Superior Spider-Man bereit."


## End of a regular villain turn, after its extra plans.
func on_villain_turn_end(_g: GameController) -> void:
	pass


## After the hero has finished, before any regular villain turn.
func after_hero_turn(_g: GameController, _hero: HeroState) -> void:
	pass


## Checked after every step with something to see and before every decision: a Villainous Plot
## without a track ends the match here (call g._lose).
func check_plot(_g: GameController) -> void:
	pass


## How much of `amount` damage the villain takes (after redirects), e.g. a cap per turn.
func limit_villain_damage(_g: GameController, amount: int) -> int:
	return amount


## The villain took `amount` damage.
func on_villain_damaged(_g: GameController, _amount: int) -> void:
	pass


func reward_override(_g: GameController, _number: int) -> String:
	return ""


func choose_move(_g: GameController, _card: MasterPlanCard) -> bool:
	return false


func replace_eliminated(_g: GameController, _old: HeroState) -> bool:
	return false


## Further villain figures beside the villain's own pawn (VillainCompanion), e.g. a
## sibling with its own location and health. The board shows and the heroes attack them.
func companions(_g: GameController) -> Array:
	return []


## Whether a companion can take damage now (besides the villain's own vulnerability).
func companion_damageable(_g: GameController, _companion: VillainCompanion) -> bool:
	return true


## `amount` damage to a companion, from an attack or an effect.
func damage_companion(_g: GameController, _companion: VillainCompanion, _amount: int) -> void:
	pass


## Whether the villain's health reaching 0 wins the match (a pair falls only together).
func defeat_wins(_g: GameController) -> bool:
	return true


## How many attacks (thug) or heroic actions (civilian) a person token at `loc` costs;
## `cost` is the printed value with the location's passives.
func person_cost(_g: GameController, _loc: LocationState, _token: String, cost: int) -> int:
	return cost


## `card` went from a hero's hand under the deck, by damage or for an effect.
func on_card_discarded(_g: GameController, _card: HeroCard) -> void:
	pass


## `card` was turned face down in the storyline.
func on_card_turned(_g: GameController, _card: HeroCard) -> void:
	pass


## Damage to `hero` in this villain turn cannot be prevented (besides the passive "unpreventable").
func hits_for_sure(_g: GameController, _hero: HeroState) -> bool:
	return false


## Resolve limited supplies before each drop.
func placement_piece(_g: GameController, token: String) -> String:
	return token


## Number of additional pieces for one group of placements at this location.
func extra_placements(_g: GameController, _index: int, _token: String) -> int:
	return 0


## A thug was defeated at `index` (by an action or an effect).
func on_thug_defeated(_g: GameController, _index: int, _piece := Sym.THUG) -> void:
	pass


## What the token in `slot` costs on top of person_cost, e.g. an armoured Doombot among others.
func slot_cost(_loc: LocationState, _slot: int, cost: int) -> int:
	return cost


## The piece that goes to the mission for a defeated `piece`.
func mission_piece(piece: String) -> String:
	return piece


## A threat that no damage, token or effect gets rid of now.
func keeps_threat(_g: GameController, _threat: ThreatCard) -> bool:
	return false


## A henchman that takes no damage now, besides its own card (ThreatCard.required_mission).
func shields_henchman(g: GameController, threat: ThreatCard) -> bool:
	return keeps_threat(g, threat)


## The henchman `threat` at `loc` just took 1 damage; it may have been the last one.
func on_henchman_damaged(_g: GameController, _loc: LocationState, _threat: ThreatCard) -> void:
	pass


## Whether `hero`, who starts the turn now, plays a random card.
func plays_at_random(_g: GameController, _hero: HeroState) -> bool:
	return false


## `hero` put down the card of this turn; GameState.turn holds the symbols it gives.
func on_hero_card(_g: GameController, _hero: HeroState) -> void:
	pass
