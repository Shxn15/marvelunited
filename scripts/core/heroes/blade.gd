extends RefCounted
## Blade: special abilities (effect ops in data/heroes/blade.json).
## Shared helpers live in HeroEffects; registered by HeroEffects.register_into.


static func register_into(library: EffectLibrary) -> void:
	library.register("hunter_skills", _hunter_skills)


static func _hunter_skills(game: GameController, _p: Dictionary, ctx: Dictionary) -> void:
	var options := [{"label":"Kein Ziel auswählen","value":{}}]
	if game.six:
		for m in game.six.members.values():
			if m.health > 0:
				options.append({"label":m.name,"value":{"kind":"six/" + m.id}})
	if game.villain.in_play:
		options.append({"label":game.villain.name,"value":{"kind":"villain"}})
	for loc in game.locations:
		if loc.has_active_threat() and loc.threat.henchman:
			options.append({"label":loc.name + " · " + loc.threat.name,"value":{"kind":"henchman","location":loc.index,"id":loc.threat.id}})
		for slot in loc.tokens.size():
			if loc.tokens[slot] == Sym.THUG:
				options.append({"label":"%s · Handlanger %d" % [loc.name, slot + 1],"value":{"kind":"thug","location":loc.index,"slot":slot}})
	var choose := func(target: Dictionary):
		game.turn["hunter_target"] = target
		game.log_msg("  Hunter Skills · Angriffe gegen das gewählte Einzelziel werden verdoppelt.")
	game.ask("Hunter Skills · Einzelziel auswählen", options, choose, ctx.hero, "option")
