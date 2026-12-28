extends RefCounted
## Rules shared by all challenges. Location keys are actual tiles because the ring
## can be rearranged. Scenario options, setup choices and the journal rebuild a save.
const LEVELS := ["standard", "moderate", "hard", "heroic"]
const TITLES := ["Standard", "Moderat", "Schwer", "Heroisch"]
const SLOTS := {Sym.THUG:12, Sym.CIVILIAN:12, "threat":6}
var difficulty := "standard"
var plan_b := false
var secret := false
var endangered := false
var links := {}
var press := {}
var exposure := {}
var concealed := {}
## Heroes with equipment cards play with them and without the double wild (Equipment).
var equipment := false
## The main hero of the Commander mode plays without the double wild.
var commander := false
var takeover_limit := 0
var excess: Array = []


func configure(scenario: Dictionary, definition: Dictionary) -> void:
	var rules: Dictionary = scenario.get("challenges", {})
	difficulty = str(rules.get("difficulty", "standard"))
	if difficulty not in LEVELS:
		difficulty = "standard"
	plan_b = rules.get("plan_b", false) and not definition.has("mode") and not scenario.has("gauntlet")
	secret = rules.get("secret_identity", false)
	endangered = rules.get("endangered_locations", false)
	equipment = rules.get("equipment", false)
	commander = CommanderMode.chosen(scenario)
	var limit := int(rules.get("takeover", 0))
	takeover_limit = limit if limit in [6, 9] else 0


func prepare_deck(h: HeroState) -> void:
	if not equipment:
		h.equipment.clear()
	for count in [1, 2]:
		var traded: bool = count == 2 and (commander or not h.equipment.is_empty())
		if difficulty != "heroic" and difficulty != LEVELS[count] and not traded:
			continue
		for c: HeroCard in h.deck.cards:
			if not c.has_special() and c.symbols.size() == count and c.symbols.count(Sym.WILD) == count:
				h.deck.cards.erase(c)
				break


func setup(g: GameController) -> void:
	var number := int(g.scenario.get("challenges", {}).get("sentinel", 0))
	if g.sentinels == null and number in [1, 2, 3]:
		g.sentinels = SentinelProtocol.new()
		g.sentinels.setup(g, [SentinelProtocol.CHALLENGE_HP[number - 1]], number)
	if secret:
		for i in [g.villain.location] + g.neighbors(g.heroes.front().location):
			var tile: LocationState = g.locations[i]
			press[tile] = int(press.get(tile, 0)) + 1
	if endangered:
		for hero: HeroState in g.heroes:
			g._add_steps([_link.bind(g, hero)])


func _link(g: GameController, hero: HeroState) -> void:
	var options := []
	for loc: LocationState in g.locations:
		if not links.has(loc):
			options.append({"label":loc.name, "value":loc, "location":loc.index})
	var pick := func(tile: LocationState) -> void:
		links[tile] = hero
		g.log_msg("  %s schützt %s (Nr. %d)." % [hero.name, tile.name, hero.index + 1])
	g.ask("Gefährdete Orte · Welchen Ort schützt %s?" % hero.name, options, pick, hero, "location", ChoiceSpots.help("%s schützt diesen Ort" % hero.name))


func overflow(g: GameController, tile: LocationState, group: Dictionary) -> void:
	if not links.has(tile):
		return
	# A placement can fail several times at one tile. Charge it once per overflow.
	var key := "risk_" + tile.id
	if group.has(key):
		return
	group[key] = true
	var h: HeroState = links[tile]
	g.log_msg("  Überlauf in %s trifft %s." % [tile.name, h.name])
	g._add_steps([g.damage_hero.bind(h, 1)])


## The excess piece goes here only after this location's overflow has resolved.
func takeover(g: GameController, token: String) -> void:
	if takeover_limit == 0 or g.game_over:
		return
	excess.append(token)
	g.log_msg("  Takeover · %s (%d/%d)." % [Sym.label(token), excess.size(), takeover_limit])
	if excess.size() >= takeover_limit:
		g._lose("Takeover · Alle %d Felder sind belegt." % takeover_limit)


func observe(g: GameController, action: String) -> void:
	if not secret or action == Sym.MOVE or g.turn.get("observed", false):
		return
	var h := g.active_hero()
	if not press.has(g.locations[h.location]) or int(exposure.get(h, 0)) >= 3:
		return
	g.turn.observed = true
	exposure[h] = int(exposure.get(h, 0)) + 1
	g.log_msg("  %s wurde beobachtet (%d/3)." % [h.name, exposure[h]])
	if exposure[h] == 3:
		concealed[h] = true
		g.log_msg("  %s ist enttarnt. 1 Schaden, nächste Karte verdeckt." % h.name)
		g.cue({"kind":"notice", "title":h.name, "message":"Enttarnt! 1 Schaden. Spiele deine nächste Karte verdeckt."})
		g._add_steps([g.damage_hero.bind(h, 1)])


func interview(g: GameController, wild: bool) -> void:
	if not secret or press.is_empty() or not g._pool_has(Sym.HEROIC):
		return
	var choices := []
	for loc: LocationState in g.locations:
		if not press.has(loc):
			continue
		for i in g.neighbors(loc.index):
			var other: LocationState = g.locations[i]
			choices.append({"label":"%s → %s" % [loc.name, other.name], "value":[loc, other]})
	var move := func(pair: Array) -> void:
		var origin: LocationState = pair[0]
		var dest: LocationState = pair[1]
		if not press.has(origin) or not g._pool_has(Sym.HEROIC):
			return
		HeroActions._pay(g, Sym.HEROIC, wild)
		press[origin] -= 1
		if press[origin] <= 0:
			press.erase(origin)
		press[dest] = int(press.get(dest, 0)) + 1
		g.log_msg("  Journalist zieht von %s nach %s." % [origin.name, dest.name])
	g.ask("Journalist versetzen · 1 Heldentat", choices, move, g.active_hero(), "location")
