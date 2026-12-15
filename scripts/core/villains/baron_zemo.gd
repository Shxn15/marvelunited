extends VillainBehaviour
## Baron Zemo: at the end of a hero's turn each crisis token of that hero covers one
## symbol of the card just played, instead of the location's end-of-turn effects.


func replaces_end_of_turn(g: GameController, hero: HeroState) -> bool:
	# Cover the card that was played, before a location can exchange it or
	# remove a Crisis token. Its replacement never inherits these markers.
	cover_symbols(g, hero, g.turn.get("entry", {}))
	return true


func cover_symbols(g: GameController, h: HeroState, entry: Dictionary) -> void:
	if not g.crisis_tokens.has(h) or entry.is_empty():
		return
	var symbols: Array = g.story_symbols(entry)
	var options := []
	for s in symbols:
		if not options.any(func(opt: Dictionary) -> bool: return opt.value == s):
			options.append({"label": Sym.label(s), "value": s})
	var cover := func(sym: String) -> void:
		g.remove_crisis(h)
		if not entry.has("covered"):
			entry.covered = []
		entry.covered.append(sym)
		g.log_msg("  Krise verdeckt " + Sym.label(sym) + ".")
		cover_symbols(g, h, entry)
	g.ask("Zemo · Welches Symbol wird verdeckt?", options, cover, h)
