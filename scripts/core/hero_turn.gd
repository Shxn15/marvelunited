class_name HeroTurn
extends RefCounted
## The heroes' turn: start (threat at the start, draw), playing a card (shared
## symbols, face-down plays, effects that work on play) and the end of the turn
## (last card, villain turn countdown, next hero). Static functions with the
## controller as first argument; GameController keeps short delegates with the
## original names, so the Callables in the step queue stay stable.
## Heroes hook in through EffectLibrary.hooks("turn_start" | "card_played" | "turn_end").

const Solo := preload("res://scripts/core/solo_mode.gd")


static func start(g: GameController) -> void:
	if g.six:
		g.six.protected_this_turn = false
	if g.gauntlet.finale and g.active_hero().eliminated:
		g.gauntlet.reinforce(g)
		return
	if g.active_hero().eliminated and g.villain.behaviour.replace_eliminated(g, g.active_hero()):
		return
	while g.active_hero().eliminated:
		if HeroReplacement.fill(g, g.active_hero()):
			return
		g.current_hero = posmod(g.current_hero + g.turn_direction, g.heroes.size())
	var h := g.active_hero()
	g.turn = {}
	if g.training_mode() and h.hand.is_empty() and h.deck.is_empty():
		var fresh := HeroState.from_dict(g.db.heroes[h.id], h.index)
		g.challenges.prepare_deck(fresh)
		h.deck = fresh.deck
		h.draw_cards(3)
	if h.hand.is_empty() and h.deck.is_empty() and (g.commander == null or not g.commander.offers(g)):
		g._lose("%s beginnt den Zug ohne Karten in Hand und Deck." % h.name)
		return
	if g.solo_mode():
		g.turn_started.emit("shield", Solo.TITLE)
	else:
		g.turn_started.emit(h.id, h.name)
	h.invulnerable = false
	h.guards.clear()
	h.specials_blanked = not h.away and g.locations[h.location].has_passive("blank_specials_lasting")
	if h.specials_blanked:
		g.log_msg("  %s · die Spezialeffekte von %s gelten bis zum nächsten Zug als leer." % [Passives.card_name(g, "blank_specials_lasting"), h.name])
	h.specials_blanked_turn = not h.away and g.locations[h.location].has_passive("blank_specials_turn")
	if h.specials_blanked_turn:
		g.log_msg("  %s · alle Spezialeffekte von %s gelten in diesem Zug als leer." % [Passives.card_name(g, "blank_specials_turn"), h.name])
	g.effect_location = -1
	for hook: Callable in g.effects.hooks("turn_start"):
		hook.call(g, h)
	g.log_msg("[color=#%s][b]Zug von %s[/b][/color]" % [h.color.to_html(false), h.name])
	var first: Array = []
	for hook: Callable in g.effects.hooks("before_draw"):
		first.append_array(hook.call(g, h))
	if first.is_empty():
		_open(g, h)
	else:
		g._add_steps(first + [_open.bind(g, h)])


## The rest of the start of a turn: the threat at the hero's location, then the draw.
static func _open(g: GameController, h: HeroState) -> void:
	var tile: LocationState = g.locations[h.location]
	if not h.ko and not g.solo_mode() and _starts_on_threat(tile) and g.villain.threats_before_draw:
		g._add_steps([g._trigger_threat.bind(tile), g._after_ambush])
	else:
		g._draw_for_turn()


static func _starts_on_threat(tile: LocationState) -> bool:
	return tile.has_active_threat() and tile.threat.trigger == "hero_starts"


static func after_ambush(g: GameController) -> void:
	if g.active_hero().ko:
		g._finish_hero_turn(false)
	else:
		g._draw_for_turn()


static func draw_for_turn(g: GameController) -> void:
	if g.commander != null:
		g.commander.start_turn(g)
	else:
		draw_card(g)


static func draw_card(g: GameController) -> void:
	var h := g.active_hero()
	var hand_before_draw := h.hand.duplicate()
	if h.ko:
		h.ko = false
		var target := int(g.scenario.get("ko_draw", 4))
		var n := h.draw_cards(maxi(0, target - h.hand.size()))
		g.log_msg("  %s steht wieder auf und zieht %d Karte(n)." % [h.name, n])
	elif g.locations[h.location].has_passive("no_draw_here") or g.turn.get("skip_draw", false):
		var why: Variant = g.turn.get("skip_draw")
		g.log_msg("  %s kann wegen \"%s\" keine Karte ziehen." % [h.name, why if why is String else g.locations[h.location].threat.name])
	else:
		var amount := 1
		for hook: Callable in g.effects.hooks("draw_count"):
			amount = int(hook.call(g, h, amount))
		var found := Equipment.Charge.search(g, h)
		if h.draw_cards(amount - int(found)) == 0 and not found:
			g.log_msg("  Deck leer - keine Karte gezogen.")
	if h.hand.is_empty() and g.commander != null:
		g._lose("%s hat keine Karte zum Spielen." % h.name)
		return
	if h.hand.is_empty():
		g.log_msg("  %s hat keine Karte zum Spielen." % h.name)
		g._add_steps([g._finish_hero_turn.bind(false)])
		return
	g.turn["drawn_cards"] = h.hand.filter(func(card): return not hand_before_draw.has(card))
	g.phase = GameController.Phase.HERO_PLAY
	var loc: LocationState = g.locations[h.location]
	g.turn["no_sharing"] = loc.has_passive("no_sharing")
	if g.forced_pick.has(h):
		g._add_steps([g._forced_card])
	elif h.random_next or g.gauntlet.random_cards or (g.villain.hero_crisis_play in ["random", "random_all"] and g.crisis_tokens.has(h)) \
			or g.locations[h.location].has_passive("random_play") or g.villain.behaviour.plays_at_random(g, h):
		h.random_next = false
		g._add_steps([g._random_card])
	if not g.solo_mode() and not g.villain.threats_before_draw and _starts_on_threat(loc):
		g._add_steps([g._trigger_threat.bind(loc)])


static func random_card(g: GameController) -> void:
	var h := g.active_hero()
	if h.ko or h.hand.is_empty():
		return
	g.log_msg("  %s spielt eine zufällige Heldenkarte." % h.name)
	var pick := g.rng.randi_range(0, h.hand.size()-1)
	if h.forced_card() >= 0:
		pick = h.forced_card()
	if g.solo_mode():
		Solo.choose_hero(g, pick)
	g._play_card(pick)
	if g.villain.hero_crisis_play == "random":
		g.remove_crisis(h)
	elif g.villain.hero_crisis_play == "random_all" and g.crisis_tokens.erase(h):
		g.log_msg("  %s legt alle Krisenmarker ab." % h.name)


## Another hero chose this hero's card (GameState.forced_pick), even over a random play.
static func forced_card(g: GameController) -> void:
	var h := g.active_hero()
	var chooser: HeroState = g.forced_pick.get(h)
	g.forced_pick.erase(h)
	if h.ko or h.hand.is_empty() or chooser == null:
		return
	var options := []
	for i in h.hand.size() if h.forced_card() < 0 else [h.forced_card()]:
		options.append({"label":h.hand[i].name + " · " + Sym.list_text(h.hand[i].symbols), "value":i, "card_index":i, "card":h.hand[i], "details":h.hand[i].describe()})
	var play := func(i: int) -> void:
		g.log_msg("  %s bestimmt die Karte von %s." % [chooser.name, h.name])
		if g.solo_mode():
			Solo.choose_hero(g, i)
		g._play_card(i)
		if g.villain.hero_crisis_play == "random":
			g.remove_crisis(h)
		elif g.villain.hero_crisis_play == "random_all":
			g.crisis_tokens.erase(h)
	g.ask("%s · Welche Karte spielt %s?" % [chooser.name, h.name], options, play, chooser, "option")


static func play_card(g: GameController, index: int) -> void:
	put_down(g, g.active_hero().hand.pop_at(index))


## `support` (CommanderMode): the "helper" the card belongs to, and "forfeit": it gives nothing.
static func put_down(g: GameController, card: HeroCard, support := {}) -> void:
	var h := g.active_hero()
	var entry := {"type":"hero", "card":card, "hero":h}
	if support.has("helper"):
		entry.helper = support.helper
	var forfeit := not str(support.get("forfeit", "")).is_empty()
	if g.challenges.concealed.erase(h) or g.locations[h.location].has_passive("face_down") or (g.villain.hero_crisis_play == "face_down" and g.crisis_tokens.has(h)):
		entry.facedown = true
		if g.villain.hero_crisis_play == "face_down":
			g.crisis_tokens.erase(h)
	g.storyline.append(entry)
	var pool := {Sym.MOVE: 0, Sym.ATTACK: 0, Sym.HEROIC: 0, Sym.WILD: 0}
	for s in GameController.story_symbols(entry) if not forfeit else []:
		pool[s] = int(pool.get(s, 0)) + 1
	var prev := g.previous_hero_entry(g.storyline.size() - 1)
	var shared := ""
	var no_sharing := bool(g.turn.get("no_sharing", false))
	if not no_sharing and not prev.is_empty() and not prev.get("facedown", false):
		for s in GameController.story_symbols(prev):
			pool[s] = int(pool.get(s, 0)) + 1
		shared = " + Symbole von \"%s\" (%s)" % [prev["card"].name, Sym.list_text(GameController.story_symbols(prev))]
	var ignored := _ignored_symbols(g, h, entry.get("facedown", false))
	g.turn = {"hero": h, "card": card, "entry": entry, "pool": pool, "spent": {}, "pool_spent": {}, "special_used": forfeit or not card.has_special()}
	g.turn["no_sharing"] = no_sharing
	g.turn["barred"] = barred_symbols(g.locations[h.location])
	g.phase = GameController.Phase.HERO_ACTIONS
	# Solo: the active hero is only known now, so its start-of-turn threat follows the play.
	var start_tile: LocationState = g.locations[h.location]
	if g.solo_mode() and _starts_on_threat(start_tile):
		g._add_steps([g._trigger_threat.bind(start_tile)])
	if g.gauntlet.finale:
		g.gauntlet.activate(g, pool)
	g.villain.behaviour.on_hero_card(g, h)
	if entry.get("facedown", false):
		g.turn.special_used = true
		_ignore_next(g, h, pool, ignored)
		g.log_msg("  %s spielt verdeckt.%s" % [h.name, shared])
		g.villain.behaviour.on_storyline_flipped(g)
		return
	if g.sentinels and g.sentinels.captive == h:
		g.log_msg("  %s ist gefangen. Verwende zuerst eine Bewegung zum Entkommen." % h.name)
		if card.has_special() and (card.mandatory or g.effects.plays_on_reveal(str(card.special_effects[0].op))):
			g.turn.special_used = true
	if card.has_special() and g.specials_blank():
		g.turn.special_used = true
		g.log_msg("  Der Spezialeffekt von \"%s\" gilt als leer." % card.name)
	_ignore_next(g, h, pool, ignored)
	g.log_msg("  %s spielt \"%s\" (%s)%s." % [h.name, card.name, Sym.list_text(card.symbols), shared])
	for hook: Callable in g.effects.hooks("card_played"):
		hook.call(g, h, card)
	if not g.turn.special_used and (card.mandatory or (card.special_effects.size() == 1 and g.effects.plays_on_reveal(str(card.special_effects[0].get("op"))))):
		g.turn["special_used"] = true
		g.challenges.observe(g, "special")
		g.log_msg("  Aktiver Spezialeffekt: " + card.special_text)
		g.queue_effects(card.special_effects, {"hero":h,"location":h.location})


## Who makes the hero ignore one symbol of this play, one entry each: the threat here, a threat that
## chose so at the start of the turn, the location itself (in solo mode only known now). On a card
## played face down only the location counts, for the symbols shared with it.
static func _ignored_symbols(g: GameController, h: HeroState, facedown := false) -> Array:
	var loc: LocationState = g.locations[h.location]
	var reasons := []
	if not facedown and (loc.has_passive("ignore_symbol") or g.turn.get("ignore_symbol", false)):
		reasons.append(Passives.card_name(g, "ignore_symbol", loc.threat.name if loc.threat else ""))
	var place := str(g.turn.get("ignore_symbol_here", ""))
	if g.solo_mode() and loc.hero_starts.get("rule") == "ignore_symbol":
		place = loc.name
	if not place.is_empty():
		reasons.append(place)
	return reasons


static func _ignore_next(g: GameController, h: HeroState, pool: Dictionary, reasons: Array) -> void:
	if reasons.is_empty():
		return
	var options := []
	for sym in Sym.ALL:
		if pool[sym] > 0:
			options.append({"value":sym,"label":Sym.label(sym)})
	g.ask("%s · Welches Symbol ignorierst du?" % reasons[0], options, func(sym: String) -> void:
		pool[sym] -= 1
		g.turn.pool_spent[sym] = int(g.turn.pool_spent.get(sym, 0)) + 1
		_ignore_next(g, h, pool, reasons.slice(1)), h)


## Actions a hero who starts the turn at `loc` cannot perform this turn.
static func barred_symbols(loc: LocationState) -> Array:
	return Sym.ALL.filter(func(sym: String) -> bool: return loc.has_passive("no_%s_actions" % sym))


static func finish(g: GameController, played: bool) -> void:
	var h := g.active_hero()
	if g.six:
		g.six.protected_this_turn = false
	for hook: Callable in g.effects.hooks("turn_end"):
		hook.call(g, h, played)
	h.specials_blanked_turn = false
	# Wer seine letzte Karte gespielt hat, fuehrt den Zug komplett aus und ist dann K.O.
	if played and h.away and h.hand.is_empty():
		h.ko = false
	if played and h.hand.is_empty() and not h.ko and not g.turn.get("entry", {}).has("helper"):
		g._knock_out(h)
	if g.commander != null:
		g.commander.end_turn(g)
	g.turn = {}
	if played:
		g.hero_cards_since_villain += 1
	if not g.solo_mode():
		g.current_hero = posmod(g.current_hero + g.turn_direction, g.heroes.size())
	if g.training_mode() and g.training_loop_hero >= 0 and g.training_loop_hero < g.heroes.size() \
			and not g.heroes[g.training_loop_hero].eliminated:
		g.current_hero = g.training_loop_hero
	if g.super_villain != null and not g.game_over:
		g._add_steps([g.super_villain.after_hero.bind(g)])
	if not g.game_over:
		var hunting := g.hunting()
		g.villain.behaviour.after_hero_turn(g, h)
		if hunting:
			g.hero_cards_since_villain = 0
			if g.villain.in_play:
				g._add_steps([g._villain_turn])
			else:
				g._add_steps([g.sentinels.after_turn.bind(g, h)])
			g._add_steps([g._start_hero_turn])
			return
		if g.sentinels and g.sentinels.challenge:
			g._add_steps([g.sentinels.after_turn.bind(g, h)])
	if (not g.training_mode() or g.training_villain_turns) and g.hero_cards_since_villain >= g.effective_villain_interval():
		g._add_steps([g._villain_turn])
	g._add_steps([g._start_hero_turn])
