extends VillainBehaviour
## Immortus cannot be damaged (data: invulnerable); the third mission wins (data: missions_win). He
## takes tokens off the missions, meddles with the storyline and turns the order of play around.

const Kit := preload("res://scripts/core/expansion_villain_effects.gd")
const Rules := preload("res://scripts/core/villain_rules.gd")
const Multiverse := preload("res://scripts/core/multiverse_locations.gd")
const CAPTAIN_MARVEL := "captain_marvel_immortus"
const STARFOX := "starfox"

## Until the next villain turn: Space Phantoms, and Starfox after he hit somebody.
var phantoms := false
var charmed := false
var _charming := false


static func register_into(library: EffectLibrary) -> void:
	library.register_hook("damaged", func(g: GameController, _h: HeroState, _amount: int) -> void:
		if g.villain.behaviour.get("_charming"):
			g.villain.behaviour.charmed = true)


func reward_override(_g: GameController, number: int) -> String:
	return "Immortus bleibt unverwundbar." if number == 2 else ""


func on_knock_out(g: GameController, _hero: HeroState) -> bool:
	g.blind_plan()
	return true


func on_villain_turn(_g: GameController) -> void:
	phantoms = false
	charmed = false


func plays_at_random(g: GameController, hero: HeroState) -> bool:
	return phantoms and g.locations[hero.location].count(Sym.THUG) > 0


func shields_henchman(_g: GameController, threat: ThreatCard) -> bool:
	return charmed and threat.id == STARFOX


## Captain Marvel strikes back at the second hit of a hero turn.
func on_henchman_damaged(g: GameController, _loc: LocationState, threat: ThreatCard) -> void:
	if threat.id != CAPTAIN_MARVEL or g.villain.resolving or g.turn.is_empty():
		return
	g.turn["marvel_hits"] = int(g.turn.get("marvel_hits", 0)) + 1
	if g.turn.marvel_hits == 2:
		g.log_msg("  Captain Marvel schlägt zurück.")
		g._add_steps([g.damage_hero.bind(g.active_hero(), 1)])


func effect(g: GameController, key: String, ctx: Dictionary) -> void:
	match key:
		"bam":
			for token: String in [Sym.THUG, Sym.CIVILIAN]:
				if Kit.discard(g, g.locations[g.villain.location], token) > 0:
					MissionRules.lose_progress(g, token)
		"thugs_elsewhere", "civilians_elsewhere":
			var token := Sym.THUG if key == "thugs_elsewhere" else Sym.CIVILIAN
			var overflowed := {}
			for loc: LocationState in g.locations:
				if loc.index != g.villain.location:
					g._add_steps([g.place_token.bind(loc.index, token, "", overflowed)])
		"timeline":
			_timeline(g)
		"history":
			_history(g)
		"influence":
			for h: HeroState in g.heroes:
				_swap_ends(g, h)
		"phantoms":
			phantoms = true
			g.log_msg("  Wer seinen Zug bei Handlangern beginnt, spielt eine zufällige Karte.")
		"starfox":
			_charming = true
			Kit.hit_near(g, ctx.location, 1)
			g._add_steps([func() -> void: _charming = false])
		"surfer":
			_surf(g, g.locations[ctx.location])
		"annihilus", "yondu":
			for i: int in [ctx.location] + g.neighbors(ctx.location):
				for h: HeroState in Rules.present(g, i):
					g._add_steps([(_cancel if key == "annihilus" else _rob).bind(g, h)])


## The face-up cards of `h` in the storyline, in order.
static func _cards(g: GameController, h: HeroState) -> Array:
	return g.storyline.filter(func(e: Dictionary) -> bool: return e.type == "hero" and e.hero == h and not e.get("facedown", false))


static func _timeline(g: GameController) -> void:
	for h: HeroState in g.heroes:
		var entries := _cards(g, h)
		var cards := entries.map(func(e: Dictionary) -> HeroCard: return e.card)
		if cards.is_empty():
			continue
		for entry: Dictionary in entries:
			g.storyline.erase(entry)
		g._shuffle(cards)
		for card: HeroCard in cards:
			h.deck.put_bottom(card)
		g.log_msg("  %s legt %d Karte(n) aus der Storyline unter das Deck." % [h.name, cards.size()])


## The order of play is clockwise by index, so whoever sits on the right is the one before.
static func _history(g: GameController) -> void:
	var seats := g.heroes.filter(func(h: HeroState) -> bool: return not h.eliminated)
	if not g.solo_mode():
		var tokens := seats.map(func(h: HeroState) -> Dictionary: return h.tokens.duplicate())
		for i in seats.size():
			seats[i].tokens.merge(tokens[(i + 1) % seats.size()], true)
		g.log_msg("  Alle Aktionsmarker wandern zum Helden auf der rechten Seite.")
		# The next hero was already called up clockwise.
		if g.turn_direction == 1 and g._start_hero_turn in g._queue:
			g.current_hero = posmod(g.current_hero - 2, g.heroes.size())
	g.turn_direction = -1
	g.log_msg("  Ab jetzt geht es gegen den Uhrzeigersinn reihum.")


static func _swap_ends(g: GameController, h: HeroState) -> void:
	var cards := _cards(g, h)
	if cards.size() < 2:
		return
	var first := _index(g, cards.front())
	var last := _index(g, cards.back())
	g.storyline[first] = cards.back()
	g.storyline[last] = cards.front()
	g.log_msg("  %s: „%s“ und „%s“ tauschen die Plätze." % [h.name, cards.front().card.name, cards.back().card.name])


static func _index(g: GameController, entry: Dictionary) -> int:
	for i in g.storyline.size():
		if is_same(g.storyline[i], entry):
			return i
	return -1


static func _surf(g: GameController, loc: LocationState) -> void:
	var n := g.locations.size()
	var distance := Rules.next_location(g, loc.index, func(l: LocationState) -> bool:
		return not l.has_active_threat() and not Rules.present(g, l.index).is_empty())
	var place := loc
	if distance > 0:
		place = g.locations[(loc.index + distance) % n]
		place.threat = loc.threat
		loc.threat = null
		g.log_msg("  Silver Surfer fliegt nach %s." % place.name)
		g.cue({"kind":"notice", "title":"Silver Surfer", "message":"Fliegt nach " + place.name})
	Kit.choose(g, Rules.present(g, place.index), 2)


static func _cancel(g: GameController, h: HeroState) -> void:
	var latest := {}
	for entry: Dictionary in g.storyline:
		if entry.type == "hero" and entry.hero == h:
			latest = entry
	var options := []
	for symbol: String in Sym.ALL:
		if not latest.is_empty() and not latest.get("facedown", false) and symbol in GameController.story_symbols(latest):
			options.append({"label":Sym.label(symbol), "value":symbol, "picture":symbol})
	if options.is_empty():
		return
	g.ask("Annihilus · Welches Symbol auf „%s“ deckst du ab?" % latest.card.name, options, func(symbol: String) -> void:
		Multiverse.cover_symbol(g, latest, symbol), h, "option")


static func _rob(g: GameController, h: HeroState) -> void:
	if h.ko:
		return
	var options := []
	for symbol: String in Sym.ALL:
		if int(h.tokens.get(symbol, 0)) > 0:
			options.append({"label":"1 %s-Marker ablegen" % Sym.label(symbol), "value":symbol})
	options.append({"label":"1 Schaden erleiden", "value":""})
	var pay := func(symbol: String) -> void:
		if symbol.is_empty():
			g.damage_hero(h, 1)
			return
		h.tokens[symbol] -= 1
		g.log_msg("  %s legt 1 %s-Marker ab." % [h.name, Sym.label(symbol)])
	g.ask("Yondu · %s legt ab oder erleidet Schaden" % h.name, options, pay, h, "option")
