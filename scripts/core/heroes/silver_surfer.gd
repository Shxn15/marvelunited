extends RefCounted
const Tiles := preload("res://scripts/core/horsemen_locations.gd")


static func register_into(library: EffectLibrary) -> void:
	library.register("near_immortality", HeroEffects.SharedOps.ongoing, true)
	library.register_hook("draw_count", _draw_count)
	library.register("dimensional_travel", _travel)


static func _draw_count(g: GameController, h: HeroState, count: int) -> int:
	return count if g.ongoing(h, "near_immortality").is_empty() else 2


static func _travel(g: GameController, _p: Dictionary, ctx: Dictionary) -> void:
	var loc: LocationState = g.locations[ctx.hero.location]
	if loc != g.villain_start:
		Tiles.replace(g, loc)
