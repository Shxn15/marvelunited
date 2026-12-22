extends VillainBehaviour
## Kang leaves and re-enters the board ("time" movement). A crisis on a location
## cancels its end-of-turn effect; a K.O. adds a master plan.
const Kit := preload("res://scripts/core/expansion_villain_effects.gd")
const Rules := preload("res://scripts/core/villain_rules.gd")


func on_knock_out(g: GameController, _hero: HeroState) -> bool:
	g.request_plan()
	return true


func on_location_crisis(_g: GameController, loc: LocationState) -> void:
	loc.end_blocked = true


func has_hud_counter() -> bool:
	return true


func bam_targets(g: GameController) -> Array:
	var targets: Array = []
	if g.villain.in_play:
		for i: int in [g.villain.location] + g.neighbors(g.villain.location):
			targets.append_array(Rules.present(g, i))
	return targets


## Effect ops only this villain uses (listed in VillainEffects.VILLAIN_RULES).
static func register_into(library: EffectLibrary) -> void:
	library.register("kang_bam", _op_kang_bam)


static func _op_kang_bam(g: GameController, _p: Dictionary, _ctx: Dictionary) -> void:
	_kang(g)


static func _kang(g: GameController) -> void:
	if not g.villain.in_play:
		g.queue_effects([{"op":"spawn", "where":"all"}], {})
	else:
		g.queue_effects([{"op":"damage_heroes", "amount":2}, {"op":"damage_heroes", "where":"adjacent"}],
			{"location":g.villain.location})
