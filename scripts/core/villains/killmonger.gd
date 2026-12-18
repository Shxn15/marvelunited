extends VillainBehaviour
## Killmonger: crisis tokens on a location block its slots. He wins once four
## locations hold at least three crises each.
const Kit := preload("res://scripts/core/expansion_villain_effects.gd")
const Rules := preload("res://scripts/core/villain_rules.gd")


func location_crisis_amount(_g: GameController, loc: LocationState, amount: int) -> int:
	amount = mini(amount, loc.free_slots())
	loc.blocked_slots += amount
	return amount


func on_location_crisis(g: GameController, _loc: LocationState) -> void:
	if g.locations.filter(func(l: LocationState) -> bool: return l.blocked_slots >= 3).size() >= 4:
		g._lose("Killmonger kontrolliert vier Orte mit je mindestens drei Krisen.")


func has_hud_counter() -> bool:
	return true


func hud_counter(g: GameController) -> String:
	return "ORTE  %d/4" % g.locations.filter(func(l: LocationState) -> bool: return l.blocked_slots >= 3).size()


## Effect ops only this villain uses (listed in VillainEffects.VILLAIN_RULES).
static func register_into(library: EffectLibrary) -> void:
	library.register("overthrow", _op_overthrow)
	library.register("replace_person", _op_replace_person)
	library.register("smuggling", _op_smuggling)


static func _op_overthrow(g: GameController, _p: Dictionary, ctx: Dictionary) -> void:
	var loc := Kit.location(g, ctx)
	var count := Kit.discard(g, loc, Sym.CIVILIAN, true)
	if count > 0:
		g.add_crisis(loc, count)


static func _op_replace_person(g: GameController, _p: Dictionary, _ctx: Dictionary) -> void:
	Kit.replace_person(g, g.locations[g.villain.location])


static func _op_smuggling(g: GameController, _p: Dictionary, ctx: Dictionary) -> void:
	Kit.replace_person(g, Kit.location(g, ctx), true)
