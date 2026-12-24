extends VillainBehaviour
## Magneto: every villain turn starts with a civilian opposite him; the heroes lose as
## soon as no civilian is left on the board. "Use Cerebro" replaces the Rescue
## Civilians mission: a heroic plus a move action in one turn add one pair of tokens.
## Magneto's Helmet blanks hero specials until the next villain turn, and he and his
## henchmen ignore the first damage of each hero turn meanwhile.

const Kit := preload("res://scripts/core/expansion_villain_effects.gd")
const Rules := preload("res://scripts/core/villain_rules.gd")
const CEREBRO := "cerebro"
const CEREBRO_PAIRS := 3

var helmet := false


static func register_into(library: EffectLibrary) -> void:
	library.register_action("use_cerebro", _cerebro_offers, _use_cerebro, "Cerebro benutzen")


static func _cerebro_mission(g: GameController) -> Dictionary:
	for m: Dictionary in g.missions:
		if m.counter == CEREBRO and not m.complete:
			return m
	return {}


## Use Cerebro: one heroic and one move action (wild counts) for one pair of tokens.
static func _cerebro_offers(g: GameController) -> Array:
	if g.phase != GameController.Phase.HERO_ACTIONS or g.is_busy() or _cerebro_mission(g).is_empty():
		return []
	var heroic := g.remaining(Sym.HEROIC)
	var move := g.remaining(Sym.MOVE)
	var wild := g.remaining(Sym.WILD)
	if maxi(0, 1 - heroic) + maxi(0, 1 - move) > wild:
		return []
	return [{"kind":"use_cerebro", "symbol":Sym.HEROIC, "label":"Cerebro benutzen · Heldentat + Bewegung"}]


static func _use_cerebro(g: GameController, _action: Dictionary) -> void:
	if _cerebro_offers(g).is_empty():
		return
	HeroActions._pay(g, Sym.HEROIC)
	HeroActions._pay(g, Sym.MOVE)
	g.log_msg("  %s benutzt Cerebro." % g.active_hero().name)
	g._mission_progress(CEREBRO, g.active_hero().location, -1)


func setup(g: GameController, _threats: Array, _start: int) -> void:
	for m: Dictionary in g.missions:
		if m.counter == Sym.CIVILIAN:
			m.merge({"id": CEREBRO, "name": "Cerebro benutzen", "counter": CEREBRO, "slots": CEREBRO_PAIRS}, true)


func on_villain_turn(g: GameController) -> void:
	helmet = false
	if not g.villain.in_play:
		return
	var opposite := posmod(g.villain.location + g.locations.size() / 2, g.locations.size())
	g.log_msg("  Magneto · 1 Zivilist am gegenüberliegenden Ort.")
	g.place_token(opposite, Sym.CIVILIAN)


func blocks_specials(_g: GameController, _hero: HeroState) -> bool:
	return helmet


func ignores_first_damage(_g: GameController) -> bool:
	return helmet


func check_plot(g: GameController) -> void:
	if g.phase != GameController.Phase.SETUP and not g.locations.any(func(l: LocationState) -> bool: return l.count(Sym.CIVILIAN) > 0):
		g._lose("Kein Zivilist ist mehr auf dem Spielbrett.")


func bam_targets(g: GameController) -> Array:
	return g.VillainRules.present(g, g.villain.location)


func effect(g: GameController, key: String, ctx: Dictionary) -> void:
	var loc: LocationState = Kit.location(g, ctx)
	match key:
		"bam":
			g.place_token(g.villain.location, Sym.THUG)
			Kit.damage(g, Rules.present(g, g.villain.location), 1)
			for i in [g.villain.location] + g.neighbors(g.villain.location):
				for h: HeroState in Rules.present(g, i):
					g._add_steps([_lose_token.bind(g, h)])
		"overflow":
			for i in [loc.index] + g.neighbors(loc.index):
				var place: LocationState = g.locations[i]
				for slot in place.tokens.size():
					if place.tokens[slot] == Sym.CIVILIAN:
						place.tokens[slot] = Sym.THUG
			g.log_msg("  Alle Zivilisten in %s und den Nachbarorten werden zu Handlangern." % loc.name)
		"helmet":
			helmet = true
			g.log_msg("  Magneto's Helmet · Spezialeffekte der Helden sind bis zum nächsten Schurkenzug aufgehoben.")
		"iron":
			var heroes: Array = g.heroes.filter(func(h: HeroState) -> bool: return not h.ko and not h.eliminated)
			for h: HeroState in heroes:
				g.add_crisis(h)
			for h: HeroState in heroes:
				g._add_steps([_iron_damage.bind(g, h)])
		"blob":
			Kit.discard_civilians(g, loc, 1)
			var here := Kit.here(g, ctx)
			var hit := func(h: HeroState) -> void:
				g.damage_hero(h, 1)
				g.add_crisis(h)
			var options := []
			for h: HeroState in here:
				options.append({"label":h.name, "value":h})
			g.ask("Blob · Wer erleidet 1 Schaden und erhält 1 Krise?", options, hit, null, "hero", ChoiceSpots.harm().merged({"crisis":1}))
		"mastermind":
			for i in [loc.index] + g.neighbors(loc.index):
				for h: HeroState in Rules.present(g, i):
					g._add_steps([_mastermind.bind(g, h)])
		"quicksilver":
			var most := -1
			var targets := []
			for h: HeroState in g.heroes:
				if h.ko or h.eliminated:
					continue
				if h.hand.size() > most:
					most = h.hand.size()
					targets = []
				if h.hand.size() == most:
					targets.append(h)
			Kit.choose(g, targets, 1)
		"scarlet_witch":
			for h: HeroState in Kit.here(g, ctx):
				if not h.hand.is_empty():
					var card: HeroCard = h.hand.pop_at(g.rng.randi_range(0, h.hand.size() - 1))
					h.removed.append(card)
					g.log_msg("  Scarlet Witch · %s entfernt \"%s\" aus dem Spiel." % [h.name, card.name])


static func _iron_damage(g: GameController, h: HeroState) -> void:
	g.damage_hero(h, int(g.crisis_tokens.get(h, 0)))


static func _lose_token(g: GameController, h: HeroState) -> void:
	var options := []
	for s in Sym.ALL:
		if int(h.tokens.get(s, 0)) > 0:
			options.append({"label":Sym.label(s), "value":s})
	var drop := func(s: String) -> void:
		h.tokens[s] -= 1
		g.log_msg("  %s legt einen %s-Marker ab." % [h.name, Sym.label(s)])
	g.ask("Magneto · %s legt einen Aktionsmarker ab" % h.name, options, drop, h, "token")


## Mastermind: a random hand card; each attack symbol on it discards a civilian there.
static func _mastermind(g: GameController, h: HeroState) -> void:
	if h.ko or h.hand.is_empty():
		return
	var card: HeroCard = h.hand[g.rng.randi_range(0, h.hand.size() - 1)]
	var attacks := card.symbols.count(Sym.ATTACK)
	g.log_msg("  Mastermind · %s deckt \"%s\" auf (%d Angriff)." % [h.name, card.name, attacks])
	if attacks > 0:
		Kit.discard_civilians(g, g.locations[h.location], attacks)


func has_hud_counter() -> bool:
	return true


func hud_counter(g: GameController) -> String:
	var civilians := 0
	for loc: LocationState in g.locations:
		civilians += loc.count(Sym.CIVILIAN)
	return "ZIVILISTEN  %d" % civilians + ("  ·  HELM" if helmet else "")
