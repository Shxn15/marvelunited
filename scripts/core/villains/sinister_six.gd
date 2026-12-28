class_name SixEncounter
extends VillainBehaviour
## The shared villain owns the deck, never an attackable seventh pawn.
## Members are kept in printed clockwise order, with stable ids for replays.

class Member extends RefCounted:
	var id: String
	var name: String
	var index: int
	var color: Color
	var bam: String
	var location: int
	var health: int
	var symbols: Array
	var art: String
	var covered := [false, false, false]

	func needs(symbol: String) -> int:
		for i in symbols.size():
			if symbols[i] == symbol and not covered[i]:
				return i
		return -1

	func vulnerable() -> bool:
		return health > 0 and not covered.has(false)

var members := {}
var reserve: Array = []
var protected_this_turn := false
var acting := ""
var activation := ""
var webbed := ""


func setup(g: GameController, _threats: Array, _start: int) -> void:
	g.six = self
	g.missions.clear()
	g.villain_interval = 2
	g.villain.in_play = false
	g.villain.hero_crisis_play = "random"
	var places := [0, 0, 1, 1, -1, -1]
	g._shuffle(places)
	for data in g.db.villains[g.villain.id].members:
		var actor: Dictionary = g.db.villains[data.id]
		var m := Member.new()
		m.id = data.id
		m.index = members.size()
		m.name = actor.name
		m.color = Color(actor.color)
		m.bam = data.bam
		m.art = data.weak_art
		m.symbols = data.symbols.duplicate()
		m.health = g.heroes.size()
		m.location = posmod(g.villain.location + int(places[m.index]), g.locations.size())
		members[m.id] = m
		g.log_msg("  %s beginnt in %s." % [m.name, g.locations[m.location].name])
	update_locations(g)


func at(index: int, vulnerable_only := false) -> Array:
	return members.values().filter(func(m): return m.location == index and m.health > 0 and (not vulnerable_only or m.vulnerable()))


func update_locations(g: GameController) -> void:
	for loc in g.locations:
		loc.occupied = not at(loc.index).is_empty()


func on_knock_out(g: GameController, _hero: HeroState) -> bool:
	g._add_steps([g.blind_plan])
	return true


func order_for(card: MasterPlanCard) -> Array:
	var live := card.order.filter(func(id): return members[id].health > 0)
	if card.activate_all:
		return live
	if live.size() == 1:
		live.append(live.front())
	return live.slice(0, 2)


func prevent_move(g: GameController, h: HeroState) -> void:
	var options := []
	for m in at(h.location):
		options.append({"label":m.name,"value":m.id})
	g.ask("Toony Web · Wessen nächste Bewegung verhindern?", options, func(id: String): webbed = id, h)


func plan(g: GameController, card: MasterPlanCard) -> void:
	protected_this_turn = false
	var order := order_for(card)
	var overflowed := {}
	var steps := []
	for i in order.size():
		var m: Member = members[order[i]]
		steps.append(_move.bind(g, m, card, i, order.size()))
		if not g.plan_bam_cancel:
			steps.append(_bam.bind(g, m, overflowed))
		if not card.activate_all:
			steps.append(_place.bind(g, m, Sym.THUG if i == 0 else Sym.CIVILIAN, overflowed))
	steps.append(_finish)
	steps.append(g._end_plan)
	g._add_steps(steps)


func _finish() -> void:
	acting = ""
	activation = ""


func _move(g: GameController, m: Member, card: MasterPlanCard, i: int, count: int) -> void:
	if m.health <= 0:
		return
	acting = m.id
	activation = "%d/%d" % [i+1, count]
	var origin := m.location
	var distance := card.move
	if webbed == m.id:
		webbed = ""
		distance = 0
	m.location = (origin + distance) % g.locations.size()
	g.villain.location = m.location
	update_locations(g)
	var message := "Zieht %d Ort(e) im Uhrzeigersinn nach %s." % [distance, g.locations[m.location].name]
	if distance == 0:
		message = "Toony Web hält %s auf." % m.name
	g.log_msg("  %s · %s · %s" % [activation, m.name, message])
	g.cue({"kind":"six_move","id":m.id,"from":origin,"steps":distance,"location":m.location,
		"message":message,"number":activation,"row":card.order.find(m.id)})
	VillainTurn.ends_move(g, m.location)
	VillainTurn.after_arrival(g, m.location, distance)


func _place(g: GameController, m: Member, token: String, overflowed: Dictionary) -> void:
	g.place_token(m.location, token, "", overflowed)


func _bam(g: GameController, m: Member, overflowed: Dictionary) -> void:
	if m.health <= 0:
		return
	var i := m.location
	var here := g.VillainRules.present(g, i)
	var steps := []
	var targets := [i]
	var message := m.bam
	match m.id:
		"doctor_octopus":
			steps.append(g.add_crisis.bind(g.locations[i]))
			for loc in g.locations:
				if loc.index != i and g.crisis_tokens.has(loc):
					targets.append(loc.index)
			_damage(g, targets, steps)
		"mysterio":
			for hero in here:
				steps.append(g.add_crisis.bind(hero))
		"kraven":
			var prey: HeroState
			for offset in g.locations.size():
				var alone := g.VillainRules.present(g, (i + offset) % g.locations.size())
				if alone.size() == 1:
					prey = alone[0]
					break
			if prey:
				targets = [prey.location]
				message = "%s ist der erste einzelne Held im Uhrzeigersinn und erleidet 2 Schaden." % prey.name
				steps.append(g.damage_hero.bind(prey, 2))
			else:
				message = "Kein Held steht allein. Hier erscheinen 2 Zivilisten."
				for n in 2:
					steps.append(_place.bind(g, m, Sym.CIVILIAN, overflowed))
		"sandman":
			m.health += 1
			_damage(g, targets, steps)
		"electro":
			targets = g.neighbors(i)
			_damage(g, targets, steps)
		"vulture":
			var loc: LocationState = g.locations[i]
			reserve.append_array(loc.tokens)
			loc.tokens.clear()
			loc.marked_slots.clear()
			message = "Vulture sammelt alle Personen hier ein. %d Marker schützen ihn beim nächsten Treffer." % reserve.size()
	g.log_msg("  %s · BAM! %s" % [m.name, message])
	g.cue({"kind":"six_bam","id":m.id,"location":i,"targets":targets,"message":message,"number":activation})
	g._add_steps(steps)


func _damage(g: GameController, indices: Array, steps: Array) -> void:
	for h in g.heroes:
		if not h.ko and h.location in indices:
			steps.append(g.damage_hero.bind(h, 1))


func special_options(g: GameController, hero: HeroState, symbol: String) -> Array:
	var result := []
	if hero != g.active_hero() or g.phase != GameController.Phase.HERO_ACTIONS:
		return result
	for m in at(hero.location):
		if m.needs(symbol) >= 0:
			result.append({"label":m.name + " · Schwachstelle", "value":"weak/" + m.id})
	return result


func actions(g: GameController, index: int, remote := false) -> Array:
	var result := []
	for m in at(index):
		if m.vulnerable() and g._pool_has(Sym.ATTACK):
			result.append({"kind":"six_attack","id":m.id,"location":index,"symbol":Sym.ATTACK,
				"label":m.name + " angreifen"})
		elif not remote:
			for s in Sym.ACTIONS:
				if m.needs(s) >= 0 and g._pool_has(s):
					result.append({"kind":"weak_spot","id":m.id,"symbol":s,
						"label":m.name + " · Schwachstelle mit " + Sym.label(s) + " füllen"})
	return result


func contribute(g: GameController, id: String, symbol: String) -> void:
	var m: Member = members.get(id)
	if not m or m.health <= 0 or g.active_hero().location != m.location:
		return
	var slot := m.needs(symbol)
	if slot < 0:
		return
	m.covered[slot] = true
	var message := "%s · %d/3" % [Sym.label(symbol), m.covered.count(true)]
	if m.vulnerable():
		message = "Schwachstelle gefunden! %s ist jetzt verwundbar." % m.name
	g.log_msg("  %s · %s" % [m.name, message])
	g.cue({"kind":"weak_spot","id":id,"slot":slot,"symbol":symbol,"location":m.location,
		"cleared":m.vulnerable(),"message":message})


func hit(g: GameController, id: String, amount: int) -> void:
	var m: Member = members.get(id)
	if not m or not m.vulnerable() or amount <= 0:
		return
	HeroEffects.note_hit(g, "six/" + id)
	if id == "vulture" and (protected_this_turn or not reserve.is_empty()):
		if not protected_this_turn:
			protected_this_turn = true
			var tokens := reserve.duplicate()
			reserve.clear()
			var overflows := {}
			for token in tokens:
				g._add_steps([_place.bind(g, m, token, overflows)])
		var message := "Vulture wehrt für diesen Zug allen Schaden ab. Seine Marker kehren an den Ort zurück."
		g.log_msg(message)
		g.cue({"kind":"notice","title":m.name,"message":message})
		return
	m.health = maxi(0, m.health - amount)
	g.log_msg("  %s erleidet %d Schaden. Noch %d Leben." % [m.name, amount, m.health])
	g.cue({"kind":"damage","actor":m,"amount":amount})
	if m.health == 0:
		g._add_steps([_retire.bind(g, m)])


func _retire(g: GameController, m: Member) -> void:
	g.villain.health -= 1
	if m.id == "mysterio":
		g.villain.hero_crisis_play = ""
	update_locations(g)
	var message := "%s besiegt! Noch %d von 6 übrig." % [m.name, g.villain.health]
	g.log_msg(message)
	g.cue({"kind":"six_defeat","id":m.id,"message":message,"location":m.location})
	if g.villain.health == 0:
		g._win("Ihr habt alle sechs Schurken besiegt!")
