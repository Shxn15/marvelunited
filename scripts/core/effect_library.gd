class_name EffectLibrary
extends RefCounted
## Registry fuer alle Effekt-Operationen ("op") aus den JSON-Daten.
##
## Ein Effekt ist ein Dictionary, z.B. {"op": "damage_heroes", "where": "villain", "amount": 2}.
## Neue Effekte: Funktion mit Signatur func(game, params: Dictionary, ctx: Dictionary)
## schreiben und mit register("name", funktion) eintragen (auch von aussen moeglich).
##
## ctx enthaelt den Kontext der Ausloesung:
##   "hero"     -> HeroState (aktiver Held bei Heldeneffekten, sonst fehlt der Eintrag)
##   "location" -> int (Bezugsort: Heldenort, Schurkenort, Ort der Bedrohung ...)
##   "threat"   -> ThreatCard (falls von einer Bedrohung ausgeloest)
##
## Ortsangaben ("where"):
##   "here"            -> ctx.location
##   "villain"         -> Ort des Schurken
##   "adjacent"        -> beide Nachbarorte von ctx.location
##   "here_and_adjacent"
##   "all"             -> alle Orte
##   "choose_adjacent" -> Spieler waehlt einen Nachbarort
##   "choose_any"      -> Spieler waehlt einen beliebigen Ort

## Operations which reveal, move, remove or replace a Master Plan. Effects with
## unrelated second parts check only their deck operation instead.
const PLAN_OPS := ["book_vishanti", "eye_agamotto", "orb_agamotto", "quantum_magic", "cat_luck",
	"avatar_of_life", "denying", "night_vision", "expert_detective", "interrogate", "pay_interrogate",
	"gifted_strategist", "accelerated_vision"]

var _ops: Dictionary = {}
var _on_play: Dictionary = {}
var _blockers: Dictionary = {}
var _guards: Dictionary = {}
var _hooks: Dictionary = {}
var _actions := {}


func _init() -> void:
	register("villain_rule", _villain_rule)
	register("damage_heroes", _damage_heroes)
	register("advance_plot", _advance_plot)
	register("spawn", _spawn)
	register("defeat_thugs", _defeat_thugs)
	register("rescue_civilians", _rescue_civilians)
	register("gain_tokens", _gain_tokens)
	register("draw", _draw)
	register("interrogate", _interrogate)
	register("move_hero", _move_hero)
	register("invulnerable", _invulnerable)
	register("set_villain_interval", _set_villain_interval)
	register("set_villain_damageable", _set_villain_damageable)
	register("log", _log_effect)
	preload("res://scripts/core/gauntlet_effects.gd").register_into(self)
	preload("res://scripts/core/horsemen_locations.gd").register_into(self)
	LocationEffects.register_into(self)
	HeroEffects.register_into(self)
	VillainEffects.register_into(self)
	preload("res://scripts/core/expansion_villain_effects.gd").register_into(self)


func _villain_rule(game: GameController, params: Dictionary, ctx: Dictionary) -> void:
	game.villain.behaviour.effect(game, params.rule, ctx)


## on_play: the special works the moment its card is played (a turn ability or a
## lasting protection), not through the special action later in the turn.
func register(op: String, fn: Callable, on_play := false) -> void:
	_ops[op] = fn
	if on_play:
		_on_play[op] = true


## Why a hero cannot use the special `op` now: fn(game, effect, hero) -> String, empty when nothing
## stands in the way. (HeroEffects.unavailable_reason knows the older ones itself.)
func register_blocker(op: String, fn: Callable) -> void:
	_blockers[op] = fn


func blocked_reason(game: GameController, effect: Dictionary, hero: HeroState) -> String:
	var op := str(effect.get("op", ""))
	return str(_blockers[op].call(game, effect, hero)) if _blockers.has(op) else ""


func plays_on_reveal(op: String) -> bool:
	return _on_play.has(op)


## Guards: lasting hero effects the damage rules ask at fixed points (stages).
##   "cover"     handler(game, hero, amount) -> bool  another hero may take the damage
##   "dodge"     handler(game, hero, amount) -> bool  the hit hero avoids or redirects it
##   "last_card" handler(game, hero) -> bool          the last hand card cannot be forced away
##   "civilian"  handler(game, location, amount) -> bool  civilians about to be discarded
##               there (amount < 0 = all) are offered protection; true = it handles the discard
## A handler that returns true has dealt with the damage (usually by queueing
## game._guard_step(hero, amount, id), which calls `step`). Lower priority runs first.
## Heroes carry their active guards in HeroState.guards until their next turn.
func register_guard(id: String, stage: String, priority: int, handler: Callable, step := Callable()) -> void:
	_guards[id] = {"id": id, "stage": stage, "priority": priority, "handler": handler, "step": step}


func guards(stage: String) -> Array:
	var list: Array = _guards.values().filter(func(g: Dictionary) -> bool: return g.stage == stage)
	list.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return a.priority < b.priority)
	return list


## Hero hooks at fixed moments of a hero turn (HeroTurn), in registration order:
##   "turn_start"  fn(game, hero)
##   "before_draw" fn(game, hero) -> Array   steps to resolve between the start and the draw
##   "card_played" fn(game, hero, card)      after the play is logged, before on-play effects
##   "turn_end"    fn(game, hero, played)    before the last-card K.O. check
##   "hero_moved"  fn(game, hero, origin, destination)  after any hero move
##   "villain_ends_move" fn(game, destination)  a villain has stopped, before the threat there reacts
##   "villain_turn_start" fn(game) -> Array   steps to resolve before the plan of a regular villain turn
##   "villain_turn_end" fn(game)              after a regular villain turn and its extra plans
##   "plan_skipped" fn(game)                  a master plan was played face down without effect
func register_hook(event: String, fn: Callable) -> void:
	if not _hooks.has(event):
		_hooks[event] = []
	_hooks[event].append(fn)


func hooks(event: String) -> Array:
	return _hooks.get(event, [])


## Extra turn actions that only one hero has (e.g. Hawkeye's Master Marksman):
##   offer(game) -> Array   actions for get_actions(), each with its "symbol"
##   run(game, action)      performs one of them
##   button                 text of the dock button
## Offered in registration order, after the threat actions of the location.
func register_action(kind: String, offer: Callable, run: Callable, button: String) -> void:
	_actions[kind] = {"offer": offer, "run": run, "button": button}


func is_extra_action(kind: String) -> bool:
	return _actions.has(kind)


func action_button(kind: String) -> String:
	return str(_actions.get(kind, {}).get("button", ""))


func extra_actions(game: GameController) -> Array:
	var offers: Array = []
	for kind: String in _actions:
		offers.append_array(_actions[kind].offer.call(game))
	return offers


## Runs an extra action; false when `action` is not one.
func run_action(game: GameController, action: Dictionary) -> bool:
	var entry: Dictionary = _actions.get(str(action.get("kind", "")), {})
	if entry.is_empty():
		return false
	entry.run.call(game, action)
	return true


func guard_step(id: String) -> Callable:
	return _guards.get(id, {}).get("step", Callable())


func has_op(op: String) -> bool:
	return _ops.has(op)


func execute(game: GameController, effect: Dictionary, ctx: Dictionary) -> void:
	if ctx.has("tile"):
		# A nested K.O. BAM! can destroy a tile before a later step resolves.
		if ctx.tile not in game.locations:
			return
		ctx.location = ctx.tile.index
	var source: ThreatCard = ctx.get("threat")
	if source != null and not source.is_active():
		return
	var op := str(effect.get("op", ""))
	if game.villain.protected_plan_deck and op in PLAN_OPS:
		return
	game.effect_location = int(ctx.get("location", -1))
	game.effect_threat = source
	if not _ops.has(op):
		push_warning("EffectLibrary: unbekannte Operation '%s'" % op)
		return
	_ops[op].call(game, effect, ctx)


# ------------------------------------------------------------------ Helfer

func resolve_locations(game: GameController, where: String, ctx: Dictionary) -> Array:
	var here := int(ctx.get("location", game.villain.location))
	match where:
		"here":
			return [here]
		"villain":
			return [game.villain.location]
		"opposite":
			return [(here + game.locations.size() / 2) % game.locations.size()]
		"adjacent":
			return game.neighbors(here)
		"here_and_adjacent":
			return [here] + game.neighbors(here)
		"villain_and_adjacent":
			return [game.villain.location] + game.neighbors(game.villain.location)
		"all":
			return range(game.locations.size())
	return [here]


## Fuehrt fn(loc_index) entweder direkt aus oder laesst den Spieler einen Ort waehlen.
## filter(loc_index) -> bool beschraenkt die Auswahl (z.B. nur Orte mit Handlangern).
func _with_location(game: GameController, where: String, ctx: Dictionary, prompt: String, filter: Callable, fn: Callable, context := {}) -> void:
	var here := int(ctx.get("location", game.villain.location))
	var candidates: Array = []
	match where:
		"choose_adjacent":
			candidates = game.neighbors(here)
		"choose_any":
			candidates = range(game.locations.size())
		_:
			for l in resolve_locations(game, where, ctx):
				fn.call(l)
			return
	var options: Array = []
	for l in candidates:
		if filter.call(l):
			options.append({"label": game.locations[l].name, "value": l, "location": l})
	if options.is_empty():
		game.log_msg("  (kein gueltiges Ziel)")
		return
	game.ask(prompt, options, fn, ctx.get("hero", null), "location", context)


func _target_heroes(game: GameController, where: String, ctx: Dictionary) -> Array:
	var locs := resolve_locations(game, where, ctx)
	var result: Array = []
	for h in game.heroes:
		if not h.ko and locs.has(h.location):
			result.append(h)
	return result


# ------------------------------------------------------------------ Operationen

func _damage_heroes(game: GameController, p: Dictionary, ctx: Dictionary) -> void:
	var targets := _target_heroes(game, str(p.get("where", "villain")), ctx)
	if targets.is_empty():
		game.log_msg("  Kein Held betroffen.")
		var fallback: Array = p.get("if_none", [])
		if not fallback.is_empty():
			game.queue_effects(fallback, ctx)
		return
	var steps := []
	for h in targets:
		steps.append(game.damage_hero.bind(h, int(p.get("amount", 1))))
	game._add_steps(steps)


func _advance_plot(game: GameController, p: Dictionary, _ctx: Dictionary) -> void:
	game.advance_plot(int(p.get("amount", 1)))


func _spawn(game: GameController, p: Dictionary, ctx: Dictionary) -> void:
	var token := str(p.get("token", Sym.THUG))
	var steps := []
	var overflowed := {}
	for l in resolve_locations(game, str(p.get("where", "here")), ctx):
		for i in int(p.get("amount", 1)):
			steps.append(game.place_token.bind(l, token, "", overflowed))
	game._add_steps(steps)


func _defeat_thugs(game: GameController, p: Dictionary, ctx: Dictionary) -> void:
	var amount := int(p.get("amount", 1))
	var has_thug := func(l): return game.locations[l].count(Sym.THUG) > 0
	var act := func(l):
		for i in amount:
			game.defeat_thug(l)
	_with_location(game, str(p.get("where", "here")), ctx, "Wo besiegst du einen Handlanger?", has_thug, act, ChoiceSpots.harm("−%d Handlanger" % amount))


func _rescue_civilians(game: GameController, p: Dictionary, ctx: Dictionary) -> void:
	var amount := int(p.get("amount", 1))
	var has_civ := func(l): return game.locations[l].count(Sym.CIVILIAN) > 0
	var act := func(l):
		for i in amount:
			game.rescue_civilian(l)
	_with_location(game, str(p.get("where", "here")), ctx, "Wo rettest du einen Zivilisten?", has_civ, act, ChoiceSpots.help("%d Zivilisten retten" % amount))


func _gain_tokens(game: GameController, p: Dictionary, ctx: Dictionary) -> void:
	var toks: Dictionary = p.get("tokens", {})
	var give := func(h):
		for k in toks.keys():
			h.tokens[k] = int(h.tokens.get(k, 0)) + int(toks[k])
		game.log_msg("  %s erhaelt Aktionsmarker: %s" % [h.name, Sym.dict_text(toks)])
	match str(p.get("target", "self")):
		"choose_hero":
			var options: Array = []
			for h in game.heroes:
				if not h.ko:
					options.append({"label": h.name, "value": h})
			var step := str(p.get("step",""))
			game.ask("%sWer erhält %s?" % [step, Sym.dict_text(toks)], options, give, ctx.get("hero", null), "hero")
		_:
			if ctx.has("hero"):
				give.call(ctx["hero"])


func _draw(game: GameController, p: Dictionary, ctx: Dictionary) -> void:
	var amount := int(p.get("amount", 1))
	var do_draw := func(h):
		var n: int = h.draw_cards(amount)
		game.log_msg("  %s zieht %d Karte(n)." % [h.name, n])
	match str(p.get("target", "self")):
		"all":
			for h in game.heroes:
				if not h.ko:
					do_draw.call(h)
		"choose_other":
			var options: Array = []
			for h: HeroState in game.other_heroes(ctx.get("hero", null)):
				options.append({"label": h.name, "value": h})
			if options.is_empty():
				return
			game.ask("Welcher Held zieht?", options, do_draw, ctx.get("hero", null), "hero")
		_:
			if ctx.has("hero"):
				do_draw.call(ctx["hero"])


func _move_hero(game: GameController, p: Dictionary, ctx: Dictionary) -> void:
	var h = ctx.get("hero", null)
	if h == null:
		return
	var where := str(p.get("where", "choose_any"))
	var not_here := func(l): return l != h.location and l != game.villain.behaviour.blocked_location(game)
	var act := func(l): game.move_hero(h, l)
	_with_location(game, where, {"location": h.location, "hero": h}, "Wohin soll %s sich bewegen?" % h.name, not_here, act)


func _invulnerable(game: GameController, _p: Dictionary, ctx: Dictionary) -> void:
	var h = ctx.get("hero", null)
	if h != null:
		h.invulnerable = true
		game.log_msg("  %s kann bis zum naechsten Zug keinen Schaden erleiden." % h.name)


func _set_villain_interval(game: GameController, p: Dictionary, _ctx: Dictionary) -> void:
	game.villain_interval = int(p.get("value", 2))
	game.log_msg("  Der Schurke steht unter Druck: Masterplan-Karte nach je %d Heldenkarten." % game.villain_interval)


func _set_villain_damageable(game: GameController, _p: Dictionary, _ctx: Dictionary) -> void:
	game.villain_damageable = true
	if game.can_damage_villain():
		game.log_msg("  %s kann jetzt Schaden erleiden!" % game.villain.name)
	else:
		game.log_msg("  Zwei Missionen erfüllt. %s ist noch geschützt." % game.villain.name)


func _log_effect(game: GameController, p: Dictionary, _ctx: Dictionary) -> void:
	game.log_msg("  " + str(p.get("text", "")))


func _interrogate(game: GameController, _params: Dictionary, ctx: Dictionary) -> void:
	var deck: Deck = game.villain.deck
	if deck.is_empty():
		game.log_msg("Das Masterplan-Deck ist leer.")
		return
	# In the early battles stones are fixed progress markers, never peek targets.
	var index := 0
	while index < deck.size() and game.gauntlet.marker(deck.cards[index]):
		index += 1
	if index >= deck.size():
		return
	var card: MasterPlanCard = deck.cards[index]
	var choose := func(bottom: bool):
		if bottom:
			# Rotate only real cards so no marker changes its slot.
			var dest := index
			for i in range(index+1, deck.size()):
				if not game.gauntlet.marker(deck.cards[i]):
					deck.cards[dest] = deck.cards[i]
					dest = i
			deck.cards[dest] = card
		game.log_msg("Verhör · %s bleibt oben." % card.name if not bottom else "Verhör · %s liegt jetzt unten." % card.name)
	game.ask("Verhör · " + card.describe(), [
		{"label": "Oben lassen", "value": false},
		{"label": "Unter das Deck legen", "value": true}
	], choose, ctx.hero, "masterplan")


