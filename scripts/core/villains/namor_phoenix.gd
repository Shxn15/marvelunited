extends PhoenixVillain
## Namor (Phoenix Five): locations with crisis tokens lose their end-of-turn effect.
## Overflow and Flood wash the civilians away and leave a crisis token; Underwater
## Battleground protects him where crisis tokens lie; Imperius Rex grows with its copies.


func on_location_crisis(_g: GameController, loc: LocationState) -> void:
	loc.end_blocked = true


func blocks_damage(g: GameController) -> bool:
	return HeroDamage.flooded(g, g.locations[g.villain.location])


func effect(g: GameController, key: String, ctx: Dictionary) -> void:
	match key:
		"flood":
			var loc := Kit.location(g, ctx)
			Kit.discard_civilians(g, loc, -1)
			g._add_steps([g.add_crisis.bind(loc)])
		"imperius":
			var count := 0
			for entry: Dictionary in g.storyline:
				if entry.type == "villain" and not entry.get("facedown", false):
					count += int(entry.card.special_effects.any(func(e: Dictionary) -> bool: return e.get("rule") == "imperius"))
			Kit.choose(g, Rules.present(g, g.villain.location), count)
