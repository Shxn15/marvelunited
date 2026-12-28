extends VillainBehaviour
## Superior Spider-Man has three missions of his own. What he rescues or defeats, and people without
## a place, fill them; the second full one ends the match. Spider-Bots (LocationState.spider_bots)
## work for him wherever they lie, one at a location.

const Kit := preload("res://scripts/core/expansion_villain_effects.gd")
const Rules := preload("res://scripts/core/villain_rules.gd")
const SLOTS := {Sym.CIVILIAN:9, Sym.THUG:9, "threat":4}
const AMBITION := "boundless_ambition"
const GENIUS := "unparalleled_genius"

var done := {Sym.CIVILIAN:0, Sym.THUG:0, "threat":0}


static func register_into(library: EffectLibrary) -> void:
	library.register_action("remove_spider_bot", _offers, _remove, "Spider-Bot entfernen")


func setup(g: GameController, _threats: Array, _start: int) -> void:
	for step: int in [-2, 2]:
		g.locations[posmod(g.villain.location + step, g.locations.size())].spider_bots = 1


func has_hud_counter() -> bool:
	return true


func hud_counter(_g: GameController) -> String:
	return "SEINE MISSIONEN  %d·%d·%d" % [done[Sym.CIVILIAN], done[Sym.THUG], done["threat"]]


func own_missions() -> Array:
	return SLOTS.keys().map(func(counter: String) -> Dictionary: return {"token":counter, "progress":done[counter], "slots":SLOTS[counter]})


func spider_bot_text() -> String:
	return "Bei jedem BAM! holt er sich hier 1 Zivilisten und 1 Handlanger. 1 Heldentat oder 1 Angriff entfernt ihn."


func advance(g: GameController, counter: String) -> void:
	if g.game_over or int(done[counter]) >= int(SLOTS[counter]):
		return
	done[counter] += 1
	g.log_msg("  Seine Mission · %s %d/%d" % [_label(counter), done[counter], SLOTS[counter]])
	if SLOTS.keys().filter(func(key: String) -> bool: return done[key] >= SLOTS[key]).size() >= 2:
		g._lose("Superior Spider-Man hat 2 seiner Missionen vollendet.")


static func _label(counter: String) -> String:
	return "Bedrohung" if counter == "threat" else Sym.label(counter)


func on_knock_out(g: GameController, _hero: HeroState) -> bool:
	advance(g, "threat")
	return true


# ---------------------------------------------------------------- the heroes against his bots

static func _offers(g: GameController) -> Array:
	if not "SLOTS" in g.villain.behaviour or g.locations[g.active_hero().location].spider_bots <= 0:
		return []
	var offers := []
	for symbol: String in [Sym.HEROIC, Sym.ATTACK]:
		if g._pool_has(symbol):
			offers.append({"kind":"remove_spider_bot", "symbol":symbol, "label":"Spider-Bot entfernen · 1 " + Sym.label(symbol)})
	return offers


static func _remove(g: GameController, action: Dictionary) -> void:
	for offer: Dictionary in _offers(g):
		if action.get("symbol") == offer.symbol:
			var loc: LocationState = g.locations[g.active_hero().location]
			HeroActions._pay(g, offer.symbol, action.get("use_wild", false))
			loc.spider_bots -= 1
			g.log_msg("  %s entfernt den Spider-Bot in %s." % [g.active_hero().name, loc.name])
			return


# ---------------------------------------------------------------- his turn

func bam_targets(g: GameController) -> Array:
	var targets := []
	for i: int in [g.villain.location] + g.neighbors(g.villain.location):
		targets.append_array(BamHits.only(Rules.present(g, i)))
	return targets


func effect(g: GameController, key: String, ctx: Dictionary) -> void:
	match key:
		"bam":
			var steps := []
			for i: int in [g.villain.location] + g.neighbors(g.villain.location):
				steps.append(_hit_one.bind(g, i, 2 if i == g.villain.location else 1))
			for loc: LocationState in g.locations:
				if loc.spider_bots > 0:
					steps.append(_collect.bind(g, loc))
			steps.append(add_bot.bind(g, g.villain.location))
			g._add_steps(steps)
		"overflow":
			advance(g, Sym.CIVILIAN if ctx.token == Sym.CIVILIAN else Sym.THUG)
		"i_am_superior":
			for i: int in [g.villain.location, posmod(g.villain.location + g.locations.size() / 2, g.locations.size())]:
				if g.locations[i].spider_bots == 0:
					_drop(g, g.locations[i])
			var targets := []
			for loc: LocationState in g.locations:
				if loc.spider_bots > 0:
					targets.append_array(Rules.present(g, loc.index))
			Kit.damage(g, targets, 1)
		"ambition":
			g.villain_delay -= 1
			g.log_msg("  Boundless Ambition · Der nächste Schurkenzug kommt 1 Karte früher.")
		"army":
			if not add_bot(g, ctx.location):
				Kit.choose(g, Rules.present(g, ctx.location), 1)
		"genius":
			for i: int in [ctx.location] + g.neighbors(ctx.location):
				for h: HeroState in Rules.present(g, i):
					g._add_steps([_turn.bind(g, h, true)])


static func _hit_one(g: GameController, index: int, amount: int) -> void:
	Kit.choose(g, Rules.present(g, index), amount)


## He rescues and defeats without the heroes' missions: the pieces go to his own cards.
func _collect(g: GameController, loc: LocationState) -> void:
	for token: String in [Sym.CIVILIAN, Sym.THUG]:
		if loc.remove_token(token):
			g.cue({"kind":"discard_tokens", "location":loc.index, "message":"Er holt sich: " + Sym.label(token)})
			advance(g, token)


## At `from` or the next location clockwise without one. False if there is none.
func add_bot(g: GameController, from: int) -> bool:
	for step in g.locations.size():
		var loc: LocationState = g.locations[(from + step) % g.locations.size()]
		if loc.spider_bots == 0:
			_drop(g, loc)
			return true
	return false


static func _drop(g: GameController, loc: LocationState) -> void:
	loc.spider_bots = 1
	g.log_msg("  Ein Spider-Bot landet in %s." % loc.name)


func on_threat_cleared(g: GameController, threat: ThreatCard) -> void:
	if threat.id == AMBITION:
		g.villain_delay += 1
		g.log_msg("  Boundless Ambition ist beseitigt: Der nächste Schurkenzug kommt 1 Karte später.")
	elif threat.id == GENIUS:
		for h: HeroState in g.heroes:
			if not h.ko and not h.eliminated:
				g._add_steps([_turn.bind(g, h, false)])


## `down`: he has to turn a face-up card with a special effect over; else he may turn one up again.
static func _turn(g: GameController, h: HeroState, down: bool) -> void:
	var options := []
	for i in g.storyline.size():
		var entry: Dictionary = g.storyline[i]
		if entry.get("hero") == h and entry.get("facedown", false) != down and (entry.card.has_special() or not down):
			options.append({"label":"#%d · %s" % [i + 1, entry.card.name], "value":i, "card":entry.card, "details":entry.card.describe()})
	if options.is_empty():
		return
	if not down:
		options.append({"label":"Keine", "value":-1})
	var turn := func(i: int) -> void:
		if i < 0:
			return
		var entry: Dictionary = g.storyline[i]
		if down:
			entry.facedown = true
			entry.erase("covered")
			g.villain.behaviour.on_storyline_flipped(g)
		else:
			entry.erase("facedown")
		g.log_msg("  %s dreht „%s“ %s." % [h.name, entry.card.name, "um" if down else "wieder auf"])
	g.ask("Unparalleled Genius · %s: Welche Karte %s?" % [h.name, "umdrehen" if down else "aufdecken"], options, turn, h, "storyline")
