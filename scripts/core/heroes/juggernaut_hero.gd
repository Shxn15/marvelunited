extends RefCounted
## Juggernaut as a hero: special abilities (effect ops in data/heroes/juggernaut_hero.json).
## Double Agent Juggernaut and Protecting the Weaklings work while their card lies face
## up in the storyline.

const Kit := preload("res://scripts/core/expansion_villain_effects.gd")


static func register_into(library: EffectLibrary) -> void:
	library.register("double_agent", _lasting.bind("Double Agent Juggernaut"), true)
	library.register("protect_weaklings", _lasting.bind("Protecting the Weaklings"), true)
	library.register("charge", _charge)
	library.register_hook("hero_moved", _entered)
	library.register_guard("protect_weaklings", "civilian", 20, _protect)


static func _lasting(game: GameController, _p: Dictionary, _ctx: Dictionary, title: String) -> void:
	game.log_msg("  %s wirkt, solange die Karte offen in der Storyline liegt." % title)


static func _faceup(game: GameController, h: HeroState, op: String) -> bool:
	if game.specials_blank(h):
		return false
	for entry: Dictionary in game.storyline:
		if game.in_force(entry, h) and not entry.get("facedown", false) and entry.card.special_effects.any(func(e: Dictionary) -> bool: return e.get("op") == op):
			return true
	return false


## Double Agent: entering a location with a henchman during his turn reveals the top plan.
static func _entered(game: GameController, h: HeroState, _origin: int, destination: int) -> void:
	if game.phase != GameController.Phase.HERO_ACTIONS or h != game.active_hero():
		return
	var loc: LocationState = game.locations[destination]
	if not game.henchmen_at(loc).is_empty() and _faceup(game, h, "double_agent"):
		HeroEffects._reveal_top_plan(game, "Double Agent Juggernaut")


## Protecting the Weaklings: a hero with the card at `loc` may take 1 damage per civilian
## that would be discarded there. `amount` < 0 means every civilian.
static func _protect(game: GameController, loc: LocationState, amount: int) -> bool:
	for h: HeroState in game.heroes_at(loc.index):
		if not h.ko and not h.eliminated and _faceup(game, h, "protect_weaklings"):
			game._add_steps([_ask.bind(game, h, loc, amount if amount >= 0 else loc.count(Sym.CIVILIAN))])
			return true
	return false


static func _ask(game: GameController, h: HeroState, loc: LocationState, left: int) -> void:
	if left <= 0 or loc.count(Sym.CIVILIAN) == 0 or game.game_over:
		return
	if h.ko or h.location != loc.index:
		Kit.discard(game, loc, Sym.CIVILIAN)
		game._add_steps([_ask.bind(game, h, loc, left - 1)])
		return
	var choose := func(protect: bool) -> void:
		if protect:
			game.log_msg("  Protecting the Weaklings · %s schützt einen Zivilisten." % h.name)
			game.damage_hero(h, 1)
		else:
			Kit.discard(game, loc, Sym.CIVILIAN)
		game._add_steps([_ask.bind(game, h, loc, left - 1)])
	game.ask("Protecting the Weaklings · Zivilist in %s soll abgelegt werden" % loc.name,
		[{"label":"1 Schaden erleiden und schützen","value":true},{"label":"Zivilist ablegen","value":false}], choose, h, "option")


## Charge: one move, then one attack.
static func _charge(game: GameController, _p: Dictionary, ctx: Dictionary) -> void:
	var hero: HeroState = ctx.hero
	var options := [{"label":"Nicht bewegen","value":-1}]
	if not game.locations[hero.location].has_passive("entangling_trap"):
		for i in game.neighbors(hero.location):
			if i != game.villain.behaviour.blocked_location(game):
				options.append({"label":game.locations[i].name, "value":i, "location":i})
	var go := func(i: int) -> void:
		if i >= 0:
			game.move_hero(hero, i)
		game._add_steps([HeroEffects._attack.bind(game, hero, hero.location, 1)])
	game.ask("Charge · Bewegung", options, go, hero, "location", {"effect":"Hierher bewegen, 1 Angriff"})
