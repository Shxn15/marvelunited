extends RefCounted
## Captain Britain: special abilities (effect ops in data/heroes/captain_britain.json).

const TITLE := "Channel Interdimensional Energy"
const TOKENS := 2


static func register_into(library: EffectLibrary) -> void:
	library.register("channel_energy", _channel)


## 1 card, or two action tokens in any mix: the first answer decides between them.
static func _channel(g: GameController, _p: Dictionary, ctx: Dictionary) -> void:
	_choose(g, ctx.hero, TOKENS)


static func _choose(g: GameController, h: HeroState, left: int) -> void:
	var options := []
	if left == TOKENS and not h.deck.is_empty():
		options.append({"label":"1 Karte ziehen", "value":ChoiceSpots.CARD})
	for symbol: String in Sym.ACTIONS:
		options.append({"label":Sym.label(symbol), "value":symbol})
	var take := func(choice: String) -> void:
		if choice == ChoiceSpots.CARD:
			h.draw_cards(1)
			g.log_msg("  %s zieht 1 Karte(n)." % h.name)
			return
		h.tokens[choice] += 1
		g.log_msg("  %s · %s-Marker für %s." % [TITLE, Sym.label(choice), h.name])
		if left > 1:
			_choose(g, h, left - 1)
	var prompt := "1 Karte ziehen oder 2 Marker nehmen?" if options.size() > Sym.ACTIONS.size() else "Noch %d Marker" % left
	g.ask("%s · %s" % [TITLE, prompt], options, take, h, "token")
