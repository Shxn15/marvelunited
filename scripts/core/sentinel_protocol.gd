class_name SentinelProtocol
extends RefCounted
## The campaign uses numbered targets and two cards. A challenge is a single
## independent hunter, reads one card and has its own fourth instruction.
## Keep the pieces out of villain_at(), henchmen and villain-only effects.

const NUMBERS := ["I", "II", "III"]
const CHALLENGE_HP := [2, 3, 4]
const ART := "res://assets/textures/sentinels/"
var units: Array = []
var targets := {} # hero index -> piece, never assigned in solo
var pile: Array = []
var challenge := 0
var captive: HeroState
var revealed: VillainCompanion
var origin := 0


func setup(g: GameController, health: Array, variant := 0) -> void:
	challenge = variant
	origin = g.villain.location
	for i in health.size():
		var number := variant if variant > 0 else i + 1
		var unit := VillainCompanion.make("sentinel_%d" % number, "Sentinel " + NUMBERS[number-1],
			Color("#ac2448"), "sentinels", origin, int(health[i]))
		units.append(unit)
		if variant == 0 and not g.solo_mode():
			targets[i] = unit
			g.log_msg("  %s jagt %s." % [unit.name, g.heroes[i].name])
	if variant == 0 and g.solo_mode():
		_refill(g)


func living() -> Array:
	return units.filter(func(u: VillainCompanion) -> bool: return u.health > 0)


func _refill(g: GameController) -> void:
	pile = living()
	g._shuffle(pile)


func vulnerable(g: GameController) -> bool:
	return challenge == 0 or g.villain_interval <= 2


func hit(g: GameController, unit: VillainCompanion, amount: int) -> void:
	if not vulnerable(g) or unit.health <= 0 or amount <= 0:
		return
	g.cue({"kind":"damage", "actor":unit, "amount":amount})
	unit.health = maxi(0, unit.health - amount)
	g.log_msg("  %s · %d/%d Leben." % [unit.name, unit.health, unit.max_health])
	if unit.health == 0:
		targets.erase(targets.find_key(unit))
		pile.erase(unit)
		if unit == revealed:
			revealed = null
		captive = null
		g.log_msg("  [b]%s wurde zerstört![/b]" % unit.name)


func after_turn(g: GameController, hero: HeroState) -> void:
	var active := living()
	if active.is_empty():
		return
	g.phase = GameController.Phase.SENTINEL
	if challenge != 0:
		_activate(g, hero, active.front())
	elif g.solo_mode():
		if pile.is_empty():
			_refill(g)
		_activate(g, hero, pile.pop_front())
	elif targets.has(hero.index):
		_activate(g, hero, targets[hero.index])
	else:
		var options := []
		for unit: VillainCompanion in active:
			options.append({"value":unit, "label":"%s · %s · %d LP" % [unit.name, g.locations[unit.location].name, unit.health]})
		g.ask("%s hat keinen Zielmarker. Wer aktiviert sich?" % hero.name, options,
			func(unit: VillainCompanion) -> void: _activate(g, hero, unit), hero)


## Read the two actual slots even if one card is face down. Resolve all moves
## before all civilians, attacks, wilds, then the special and the final hit.
func _activate(g: GameController, hero: HeroState, unit: VillainCompanion) -> void:
	revealed = unit
	var symbols := []
	var special := false
	var seen := 0
	for i in range(g.storyline.size()-1, -1, -1):
		var entry: Dictionary = g.storyline[i]
		if entry.type != "hero":
			continue
		if seen == 0:
			special = not entry.get("facedown", false) and entry.card.has_special()
		symbols.append_array(GameController.story_symbols(entry))
		seen += 1
		if seen == (1 if challenge else 2):
			break
	var steps := []
	var ordered := []
	var overflowed := {}
	for sym: String in [Sym.MOVE, Sym.HEROIC, Sym.ATTACK, Sym.WILD]:
		for i in symbols.count(sym):
			ordered.append(sym)
			steps.append(_instruction.bind(g, unit, hero, sym, overflowed))
	if not challenge:
		if special:
			steps.append(g.advance_plot.bind(1))
		steps.append(_target_hit.bind(g, unit, hero))
		if g.solo_mode() and pile.is_empty():
			steps.append(_refill.bind(g))
	var title := "%s  ›  %s" % [unit.name, hero.name]
	var text := Sym.list_text(ordered) if not ordered.is_empty() else "Keine Symbole"
	if special and not challenge:
		text += "  ·  Spezial +1"
	g.log_msg("  [b]%s[/b] · %s" % [title, text])
	g.cue({"kind":"notice", "title":title, "message":text, "sentinel":unit.id})
	g._add_steps(steps)


func _instruction(g: GameController, unit: VillainCompanion, hero: HeroState, sym: String, overflowed: Dictionary) -> void:
	if unit.health <= 0:
		return
	g.effect_location = unit.location
	match sym:
		Sym.MOVE:
			_approach(g, unit, hero)
		Sym.HEROIC:
			g.place_token(unit.location, Sym.CIVILIAN, "", overflowed)
		Sym.ATTACK:
			var options := _heroes(g, unit)
			if options.is_empty() and challenge:
				_approach(g, unit, hero)
			else:
				g.ask("%s · Wer erleidet 1 Schaden?" % unit.name, options, g.damage_hero.bind(1), hero, "hero", ChoiceSpots.harm())
		Sym.WILD:
			_wild(g, unit, hero)


func _heroes(g: GameController, unit: VillainCompanion) -> Array:
	var choices := []
	for h: HeroState in g.VillainRules.present(g, unit.location):
		choices.append({"label":h.name, "value":h})
	return choices


func _approach(g: GameController, unit: VillainCompanion, hero: HeroState) -> void:
	if hero.away:
		return
	if unit.location == hero.location:
		if not challenge:
			g.advance_plot(1)
		return
	var n := g.locations.size()
	var clockwise := posmod(hero.location - unit.location, n)
	var places := []
	if clockwise * 2 <= n:
		places.append(posmod(unit.location + 1, n))
	if clockwise * 2 >= n:
		places.append(posmod(unit.location - 1, n))
	var move := func(index: int) -> void:
		unit.location = index
		if captive:
			captive.location = index
		g.log_msg("  %s zieht nach %s." % [unit.name, g.locations[index].name])
		g.cue({"kind":"sentinel_move", "id":unit.id, "location":index})
	g.VillainRules.choose_place(g, places, "%s · Beide Wege zu %s sind gleich kurz" % [unit.name, hero.name], move,
		ChoiceSpots.harm("%s zieht hierher" % unit.name))


func _target_hit(g: GameController, unit: VillainCompanion, hero: HeroState) -> void:
	if unit.health > 0 and hero.location == unit.location and not hero.ko:
		g.effect_location = unit.location
		g.log_msg("  %s trifft sein Ziel %s." % [unit.name, hero.name])
		g.damage_hero(hero, 1)


func _wild(g: GameController, unit: VillainCompanion, hero: HeroState) -> void:
	match challenge:
		0:
			if unit.health == unit.max_health:
				g.advance_plot(1)
				return
			var factories := g.locations.filter(func(l): return l.has_passive("sentinel_production")).size()
			unit.health = mini(unit.max_health, unit.health + factories)
		1:
			unit.health += 1
		2:
			for entry: Dictionary in g.storyline:
				if entry.get("hero") == hero and not entry.get("facedown", false) and entry.card.has_special():
					entry.facedown = true
					g.villain.behaviour.on_card_turned(g, entry.card)
					entry.erase("covered")
					g.log_msg("  %s dreht %s um." % [unit.name, entry.card.name])
					g.villain.behaviour.on_storyline_flipped(g)
					break
			return
		3:
			if captive:
				g.damage_hero(captive, 1)
			else:
				var grab := func(h: HeroState) -> void:
					captive = h
					g.log_msg("  %s hält %s fest. Mit einer Bewegung entkommen." % [unit.name, h.name])
				g.ask("%s · Wen hält er fest?" % unit.name, _heroes(g, unit), grab, hero, "hero", ChoiceSpots.harm())
			return
	g.log_msg("  %s hat jetzt %d Leben." % [unit.name, unit.health])
	g.cue({"kind":"notice","title":unit.name,"message":"Produktion  ·  %d Leben" % unit.health})


func escape(g: GameController, wild: bool) -> void:
	if captive == g.active_hero() and g._pool_has(Sym.MOVE):
		HeroActions._pay(g, Sym.MOVE, wild)
		g.log_msg("  %s entkommt und bleibt am Ort." % captive.name)
		captive = null
