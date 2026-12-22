extends RefCounted
## Read-only descriptions and timing for villain playback.


static func threat_text(game: GameController, e: Dictionary) -> String:
	var loc: LocationState = game.locations[e.location]
	var trigger := "BAM!" if e.trigger == "bam" else "Ankunft"
	if e.trigger == "placed":
		trigger = "Auslegen"
	elif e.trigger == "hero_starts":
		trigger = "Zugbeginn"
	var prefix := "%s in %s löst die Gefahr aus. " % [trigger,loc.name]
	if loc.threat and not loc.threat.effects.is_empty() and loc.threat.effects[0].op == "clone_spawn":
		if game.heroes_at(e.location).any(func(h): return not h.ko):
			return "Ein Handlanger soll in %s erscheinen. Die Helden vor Ort können ihn aufhalten." % loc.name
		return prefix + "Kein Held kann den Klon aufhalten. 1 Handlanger erscheint."
	if loc.threat and not loc.threat.effects.is_empty() and not game.heroes_at(e.location).any(func(h): return not h.ko):
		match loc.threat.effects[0].op:
			"hydra_henchman":
				return prefix + "Kein Held vor Ort. Niemand nimmt Schaden."
	return prefix + str(e.message)


static func reading_time(message: String) -> float:
	return clampf(0.55 + message.length() / 31.0,1.65,5.60)


static func wave_text(game: GameController, wave: Array) -> String:
	var destinations := {}
	for e in wave:
		if e.kind not in ["drop","overflow"]:
			continue
		if not destinations.has(e.origin):
			destinations[e.origin] = []
		destinations[e.origin].append(e.token)
	var lines := PackedStringArray()
	for i in destinations:
		var tokens: Array = destinations[i]
		var amounts := PackedStringArray()
		for token in [Sym.THUG,Sym.DOOMBOT,Sym.CIVILIAN]:
			var n := tokens.count(token)
			if n > 0:
				var plural := {Sym.CIVILIAN:"Zivilisten", Sym.DOOMBOT:"Doombots"}
				amounts.append("%d %s" % [n, plural.get(token, Sym.label(token)) if n > 1 else Sym.label(token)])
		var place: String = game.locations[i].name
		if i == game.villain.location:
			lines.append("%s am Ort von %s.\n%s" % [" + ".join(amounts),game.villain.name,place])
		else:
			var side := "Links" if i == game.neighbors(game.villain.location)[0] else "Rechts"
			lines.append("%s  ·  %s\n%s" % [side," + ".join(amounts),place])
	return "\n".join(lines)
