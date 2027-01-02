extends VillainBehaviour
## Emperor Doom: Doombots count as thugs and go to the mission as such; one with a crisis token
## (LocationState.marked_slots) costs 2 attacks. Without a place for a Doombot the heroes lose, and
## clearing Purple Man wins.

const Kit := preload("res://scripts/core/expansion_villain_effects.gd")
const Rules := preload("res://scripts/core/villain_rules.gd")
const PURPLE_MAN := "purple_man"

## Until the next villain turn: Rapid Escape Plan, End to All Wars.
var escaping := false
var at_peace := false


func slot_cost(loc: LocationState, slot: int, cost: int) -> int:
	return maxi(cost, 2) if loc.matches(slot, Sym.DOOMBOT) and slot in loc.marked_slots else cost


func mission_piece(_piece: String) -> String:
	return Sym.THUG


func on_knock_out(g: GameController, hero: HeroState) -> bool:
	g._add_steps([g.place_token.bind(hero.location, Sym.DOOMBOT)])
	return true


func on_villain_turn(_g: GameController) -> void:
	escaping = false
	at_peace = false


# ---------------------------------------------------------------- Purple Man

func keeps_threat(g: GameController, threat: ThreatCard) -> bool:
	return threat.id == PURPLE_MAN and g.missions_completed < 3


## All of his health in one hero turn, or none.
func after_hero_turn(g: GameController, _hero: HeroState) -> void:
	_recover(g)


func on_villain_turn_end(g: GameController) -> void:
	_recover(g)


func _recover(g: GameController) -> void:
	for loc: LocationState in g.locations:
		if loc.has_active_threat() and loc.threat.id == PURPLE_MAN and loc.threat.remaining_health() < int(loc.threat.requirements[Sym.ATTACK]):
			loc.threat.restore()
			g.log_msg("  Purple Man ignoriert den Schaden dieses Zugs.")


func on_threat_cleared(g: GameController, threat: ThreatCard) -> void:
	if threat.id == PURPLE_MAN:
		g._win("Purple Man ist beseitigt. Niemand gehorcht Emperor Doom mehr!")


# ---------------------------------------------------------------- his turn

func bam_targets(g: GameController) -> Array:
	return Rules.present(g, g.villain.location) if g.villain_interval <= 2 else []


func effect(g: GameController, key: String, ctx: Dictionary) -> void:
	match key:
		"bam":
			_bam(g)
		"overflow":
			_overflow(g, int(ctx.location))
		"escape":
			escaping = true
			g.log_msg("  Betritt ein Held seinen Ort, flieht Emperor Doom.")
		"hunger":
			_recover_health(g)
		"crime":
			for loc: LocationState in g.locations:
				for slot in loc.tokens.size():
					if loc.tokens[slot] == Sym.THUG:
						loc.tokens[slot] = Sym.CIVILIAN
			g.log_msg("  Alle Handlanger werden zu Zivilisten.")
			g.cue({"kind":"notice", "title":"Ending Crime", "message":"Alle Handlanger werden zu Zivilisten."})
		"advanced":
			var places: Array = [g.villain.location] + g.neighbors(g.villain.location)
			g._add_steps(_drops(g, places, Sym.DOOMBOT) + [_armour.bind(g, places)])
		"poverty":
			g._add_steps(_drops(g, _with(g, Sym.CIVILIAN), Sym.CIVILIAN))
		"wars":
			at_peace = true
			g.log_msg("  Jeder Held verliert in seinem nächsten Zug 1 Angriff.")
		"doombots", "loyal":
			for i: int in _with(g, Sym.DOOMBOT if key == "doombots" else Sym.CIVILIAN):
				g._add_steps([_hit_one.bind(g, i)])


static func _hit_one(g: GameController, index: int) -> void:
	Kit.choose(g, Rules.present(g, index), 1)


static func _with(g: GameController, token: String) -> Array:
	return range(g.locations.size()).filter(func(i: int) -> bool: return g.locations[i].count(token) > 0)


static func _drops(g: GameController, places: Array, token: String) -> Array:
	var overflowed := {}
	return places.map(func(i: int) -> Callable: return g.place_token.bind(i, token, "", overflowed))


func _bam(g: GameController) -> void:
	if g.villain_interval > 2:
		g.villain_delay -= 1
		g.log_msg("  Der nächste Schurkenzug kommt 1 Karte früher.")
		return
	Kit.damage(g, Rules.present(g, g.villain.location), 1)
	g._add_steps([g.place_token.bind(g.villain.location, Sym.DOOMBOT), func() -> void:
		g.villain_delay += 1
		g.log_msg("  Der nächste Schurkenzug kommt 1 Karte später.")])


static func _overflow(g: GameController, from: int) -> void:
	var distance := Rules.next_location(g, from, func(l: LocationState) -> bool: return l.free_slots() > 0)
	if distance == 0:
		g._lose("Kein Ort hat noch Platz für einen Doombot.")
	else:
		g.place_token(posmod(from + distance, g.locations.size()), Sym.DOOMBOT)


static func _recover_health(g: GameController) -> void:
	var v := g.villain
	var gain := mini(_with(g, Sym.CIVILIAN).size(), maxi(0, v.max_health - v.health))
	v.health += gain
	g.log_msg("  Emperor Doom erhält %d Leben zurück (%d/%d)." % [gain, v.health, v.max_health])


static func _armour(g: GameController, places: Array) -> void:
	for i: int in places:
		var loc: LocationState = g.locations[i]
		for slot in loc.tokens.size():
			if loc.tokens[slot] == Sym.DOOMBOT and slot not in loc.marked_slots:
				loc.marked_slots.append(slot)
	g.log_msg("  Die Doombots hier und nebenan tragen Krisenmarker und kosten 2 Angriffe.")


# ---------------------------------------------------------------- until his next turn

func on_hero_moved(g: GameController, _hero: HeroState, origin: int, destination: int) -> void:
	if escaping and origin != destination and destination == g.villain.location:
		g._add_steps([_flee.bind(g)])


func _flee(g: GameController) -> void:
	var at := g.villain.location
	if escaping and not g.heroes_at(at).is_empty():
		var n := g.locations.size()
		g._arrive((at + n / 2) % n, 0, 1, "Rapid Escape Plan")


func on_hero_card(g: GameController, hero: HeroState) -> void:
	if at_peace and int(g.turn.pool.get(Sym.ATTACK, 0)) > 0:
		g.turn.pool[Sym.ATTACK] -= 1
		g.turn.pool_spent[Sym.ATTACK] = int(g.turn.pool_spent.get(Sym.ATTACK, 0)) + 1
		g.log_msg("  End to All Wars · %s gibt 1 Angriff auf." % hero.name)
