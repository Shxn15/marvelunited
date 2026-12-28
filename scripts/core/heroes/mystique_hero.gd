extends RefCounted
## Mystique as a hero: special abilities (effect ops in data/heroes/mystique_hero.json).
## Metamorph is armed on her face-up storyline card and works during the next villain
## turn: damage to her may go to a henchman or thug at her location instead.

const ARMED := "metamorph_armed"


static func register_into(library: EffectLibrary) -> void:
	library.register("spymaster_nearby", _spymaster_nearby, true)
	library.register("metamorph", _metamorph, true)
	library.register_guard("metamorph", "dodge", 21, _dodge, _redirect)
	library.register_hook("villain_turn_end", _disarm)


## Spymaster: the next master plan adds no civilians or thugs at one chosen location
## (her own or an adjacent one).
static func _spymaster_nearby(game: GameController, _p: Dictionary, ctx: Dictionary) -> void:
	var hero: HeroState = ctx.hero
	var options := []
	for i in [hero.location] + game.neighbors(hero.location):
		options.append({"label":game.locations[i].name, "value":i, "location":i})
	var guard := func(i: int) -> void:
		game.next_spawn_block = i
		game.log_msg("  Spymaster schützt %s beim nächsten Masterplan." % game.locations[i].name)
	game.ask("Spymaster · Welchen Ort schützen?", options, guard, hero, "location", ChoiceSpots.help("Nächster Masterplan: keine neuen Marker"))


static func _metamorph(game: GameController, _p: Dictionary, ctx: Dictionary) -> void:
	var entry: Dictionary = game.turn.get("entry", {})
	if not entry.is_empty():
		entry[ARMED] = true
	game.log_msg("  Metamorph · %s kann im nächsten Schurkenzug Schaden umleiten." % ctx.hero.name)


static func _armed(game: GameController, h: HeroState) -> bool:
	if game.phase != GameController.Phase.VILLAIN or game.specials_blank(h):
		return false
	return game.storyline.any(func(e: Dictionary) -> bool: return e.get(ARMED, false) and game.in_force(e, h) and not e.get("facedown", false))


static func _disarm(game: GameController) -> void:
	for entry: Dictionary in game.storyline:
		entry.erase(ARMED)


static func _targets(game: GameController, h: HeroState) -> Array:
	return HeroEffects._targets(game, h.location, 1).filter(func(o: Dictionary) -> bool: return o.value in ["thug", "henchman"])


static func _dodge(game: GameController, h: HeroState, amount: int) -> bool:
	if not _armed(game, h) or _targets(game, h).is_empty():
		return false
	game._add_steps([game._guard_step.bind(h, amount, "metamorph")])
	return true


static func _redirect(game: GameController, h: HeroState, amount: int) -> void:
	if amount <= 0 or h.ko or h.invulnerable or game.game_over:
		return
	var options := _targets(game, h)
	if options.is_empty():
		HeroDamage._deal_hero_damage(game, h, amount)
		return
	options.append({"label":"Schaden selbst erleiden","value":"self"})
	var choose := func(kind: String) -> void:
		if kind == "self":
			HeroDamage._deal_hero_damage(game, h, 1)
		else:
			game.log_msg("  Metamorph · %s leitet 1 Schaden um." % h.name)
			HeroEffects._hit(game, h.location, kind, 1)
		if amount > 1:
			game._add_steps([game._guard_step.bind(h, amount - 1, "metamorph")])
	game.ask("Metamorph · Schaden umleiten", options, choose, h, "option", ChoiceSpots.harm("1 Schaden"))
