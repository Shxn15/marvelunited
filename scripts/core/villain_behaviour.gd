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


## Setup after the threats were shuffled and dealt and the master plan was shuffled.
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
