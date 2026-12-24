extends RefCounted
## Colossus: special abilities (effect ops in data/heroes/colossus.json).
## Organic Steel Body (starting hand): while face up in the storyline he ignores the
## first damage of each villain turn.

const USED := "steel_used"


static func register_into(library: EffectLibrary) -> void:
	library.register("fastball_special", _fastball_special)
	library.register("organic_steel_body", _organic_steel_body, true)
	library.register_guard("organic_steel_body", "dodge", 11, _steel)
	library.register_hook("villain_turn_end", _rearm)


## Fastball Special: another hero here flies to an adjacent location and attacks there
## once per attack symbol printed at the bottom of the cards in their hand.
static func _fastball_special(game: GameController, _p: Dictionary, ctx: Dictionary) -> void:
	var hero: HeroState = ctx.hero
	var options := []
	for other: HeroState in game.heroes_at(hero.location):
		if other != hero and not other.ko and not other.eliminated:
			options.append({"label":other.name, "value":other})
	var pick := func(other: HeroState) -> void:
		var places := []
		for i in game.neighbors(hero.location):
			if i != game.villain.behaviour.blocked_location(game):
				places.append({"label":game.locations[i].name, "value":i, "location":i})
		var throw := func(i: int) -> void:
			game.move_hero(other, i)
			var attacks := 0
			for card: HeroCard in other.hand:
				attacks += card.symbols.count(Sym.ATTACK)
			game.log_msg("  Fastball Special · %s zeigt %d Handkarte(n) mit %d Angriff(en)." % [other.name, other.hand.size(), attacks])
			game._add_steps([HeroEffects._attack.bind(game, other, i, attacks)])
		game.ask("Fastball Special · Wohin wirfst du %s?" % other.name, places, throw, hero, "location")
	game.ask("Fastball Special · Welchen Helden werfen?", options, pick, hero, "hero", ChoiceSpots.move())


static func _organic_steel_body(game: GameController, _p: Dictionary, _ctx: Dictionary) -> void:
	game.log_msg("  Organic Steel Body wirkt, solange die Karte offen in der Storyline liegt.")


static func _steel(game: GameController, h: HeroState, amount: int) -> bool:
	if game.phase != GameController.Phase.VILLAIN or game.specials_blank(h):
		return false
	for entry: Dictionary in game.storyline:
		if entry.get("hero") == h and not entry.get("facedown", false) and not entry.get(USED, false) \
				and entry.card.special_effects.any(func(e: Dictionary) -> bool: return e.get("op") == "organic_steel_body"):
			entry[USED] = true
			game.log_msg("  Organic Steel Body · %s ignoriert 1 Schaden." % h.name)
			HeroDamage._apply_hero_damage(game, h, amount - 1)
			return true
	return false


static func _rearm(game: GameController) -> void:
	for entry: Dictionary in game.storyline:
		entry.erase(USED)
