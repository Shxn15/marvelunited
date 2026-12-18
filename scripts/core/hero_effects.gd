class_name HeroEffects
extends RefCounted

## Heroes whose special abilities need their own code (scripts/core/heroes/<id>.gd).
const HERO_RULES := [
	preload("res://scripts/core/heroes/adam_warlock.gd"),
	preload("res://scripts/core/heroes/ant_man.gd"),
	preload("res://scripts/core/heroes/black_cat.gd"),
	preload("res://scripts/core/heroes/blade.gd"),
	preload("res://scripts/core/heroes/captain_america.gd"),
	preload("res://scripts/core/heroes/doctor_strange.gd"),
	preload("res://scripts/core/heroes/drax.gd"),
	preload("res://scripts/core/heroes/elektra.gd"),
	preload("res://scripts/core/heroes/gamora.gd"),
	preload("res://scripts/core/heroes/ghost_rider.gd"),
	preload("res://scripts/core/heroes/ghost_spider.gd"),
	preload("res://scripts/core/heroes/groot.gd"),
	preload("res://scripts/core/heroes/hawkeye.gd"),
	preload("res://scripts/core/heroes/howard_the_duck.gd"),
	preload("res://scripts/core/heroes/hulk.gd"),
	preload("res://scripts/core/heroes/jessica_jones.gd"),
	preload("res://scripts/core/heroes/korg.gd"),
	preload("res://scripts/core/heroes/luke_cage.gd"),
	preload("res://scripts/core/heroes/mantis.gd"),
	preload("res://scripts/core/heroes/miles_morales.gd"),
	preload("res://scripts/core/heroes/mockingbird.gd"),
	preload("res://scripts/core/heroes/moon_knight.gd"),
	preload("res://scripts/core/heroes/ms_marvel.gd"),
	preload("res://scripts/core/heroes/nebula.gd"),
	preload("res://scripts/core/heroes/nick_fury.gd"),
	preload("res://scripts/core/heroes/nova.gd"),
	preload("res://scripts/core/heroes/okoye.gd"),
	preload("res://scripts/core/heroes/punisher.gd"),
	preload("res://scripts/core/heroes/rocket.gd"),
	preload("res://scripts/core/heroes/scarlet_witch.gd"),
	preload("res://scripts/core/heroes/shang_chi.gd"),
	preload("res://scripts/core/heroes/she_hulk.gd"),
	preload("res://scripts/core/heroes/shuri.gd"),
	preload("res://scripts/core/heroes/spider_ham.gd"),
	preload("res://scripts/core/heroes/spider_man.gd"),
	preload("res://scripts/core/heroes/spider_man_2099.gd"),
	preload("res://scripts/core/heroes/spider_woman.gd"),
	preload("res://scripts/core/heroes/squirrel_girl.gd"),
	preload("res://scripts/core/heroes/star_lord.gd"),
	preload("res://scripts/core/heroes/vision.gd"),
	preload("res://scripts/core/heroes/war_machine.gd"),
	preload("res://scripts/core/heroes/wasp.gd"),
	preload("res://scripts/core/heroes/yondu.gd"),
]


static func register_into(library: EffectLibrary) -> void:
	for rules in HERO_RULES:
		rules.register_into(library)
	library.register("remote_attack", _remote_attack)
	library.register("energy_projection", _energy)
	library.register("bonus_actions", _bonus_actions)
	library.register("local_attack", _local_attack)
	library.register("defeat_all_thugs", _defeat_all_thugs)
	library.register("anywhere_attack", _anywhere_attack)
	library.register("draw_to_hand_size", _draw_to_hand_size)
	library.register("split_nearby_attack", _split_nearby_attack)
	library.register("turn_ability", _turn_ability, true)

static func unavailable_reason(game: GameController, card: HeroCard, hero: HeroState) -> String:
	for effect in card.special_effects:
		if effect.get("op") in ["local_attack","great_power","anywhere_attack","remote_attack"] and can_redirect_attack(game, hero):
			continue
		match str(effect.get("op", "")):
			"give_other_wild", "give_other_token", "move_other_adjacent":
				if not game.heroes.any(func(h): return h != hero and not h.ko):
					return "Kein anderer aktiver Held verfügbar."
			"swap_threats":
				if game.villain.behaviour.protects_threats(game):
					return "Offener Masterplan schützt die Bedrohungen."
				if game.locations.filter(func(l): return l.has_active_threat()).size() < 2:
					return "Es sind weniger als zwei Bedrohungen im Spiel."
			"delay_villain":
				if not game.villain_at(hero.location):
					return "Du musst am Ort des Schurken sein."
			"defeat_all_thugs":
				if game.locations[hero.location].count(Sym.THUG) == 0:
					return "An diesem Ort gibt es keine Handlanger."
			"great_power":
				if _targets(game, hero.location, 3).is_empty():
					return "An diesem Ort gibt es kein angreifbares Ziel."
			"great_responsibility":
				if game.locations[hero.location].count(Sym.CIVILIAN) == 0:
					return "An diesem Ort gibt es keine Zivilisten."
			"anywhere_attack":
				if not game.locations.any(func(l): return not _targets(game, l.index, int(effect.get("amount", 1))).is_empty()):
					return "Kein angreifbares Ziel."
			"local_attack":
				if _targets(game, hero.location, int(effect.get("amount", 1))).is_empty():
					return "An diesem Ort gibt es kein angreifbares Ziel."
			"remote_attack":
				var has_target := false
				for i in game.neighbors(hero.location):
					if not _targets(game, i, int(effect.amount)).is_empty():
						has_target = true
				if not has_target:
					return "An keinem Nachbarort gibt es ein angreifbares Ziel."
			"neutron_disintegrator":
				if game.turn.get("attack_action_used", false):
					return "Diese Fähigkeit muss vor allen Angriffen benutzt werden."
				if _neutron_targets(game,hero).is_empty():
					return "Kein angreifbarer Schurke oder Scherge mit mehr als einem Leben am Ort."
			"quantum_leap":
				if not game.turn.spent.is_empty():
					return "Quantum Leap muss vor dem Verbrauch von Aktionssymbolen gespielt werden."
				var has_card := false
				for i in range(game.storyline.size() - 1):
					if game.storyline[i].get("hero") == hero and not game.storyline[i].get("facedown", false):
						has_card = true
				if not has_card:
					return "Noch keine eigene frühere Karte in der Storyline."
	return ""


static func _targets(game: GameController, loc_index: int, damage: int) -> Array:
	var loc: LocationState = game.locations[loc_index]
	var options := []
	if loc.count(Sym.THUG) > 0 and damage >= game._person_cost(loc, Sym.THUG):
		options.append({"label":"Handlanger","value":"thug"})
	if game.can_hit_henchman(loc):
		options.append({"label":loc.threat.name,"value":"henchman"})
	if game.six:
		for m in game.six.at(loc_index, true):
			options.append({"label":m.name,"value":"six/" + m.id})
	if game.villain.location == loc_index and game.can_damage_villain():
		options.append({"label":game.villain.name,"value":"villain"})
	return options

static func _hit(game: GameController, loc_index: int, kind: String, amount: int) -> void:
	var loc: LocationState = game.locations[loc_index]
	if kind.begins_with("six/") and game.six:
		var id := kind.get_slice("/", 1)
		if game.six.members[id].location == loc_index:
			game.six.hit(game, id, amount)
		return
	match kind:
		"thug":
			if amount >= game._person_cost(loc, Sym.THUG):
				game.defeat_thug(loc_index)
		"henchman":
			if game.can_hit_henchman(loc):
				for i in amount:
					if game.contribute_threat(loc, Sym.ATTACK):
						game._threat_cleared(loc)
						break
		"villain":
			if game.can_damage_villain():
				game.damage_villain(amount)

static func can_redirect_attack(game: GameController, hero: HeroState) -> bool:
	return game.gauntlet.can_spend_special(game, hero, Sym.ATTACK) or (game.six != null and not game.six.special_options(game, hero, Sym.ATTACK).is_empty())


static func _attack(game: GameController, hero: HeroState, loc_index: int, amount: int, single: bool = false, reward: String = "") -> void:
	if amount <= 0 or game.game_over:
		return
	var targets := _targets(game, loc_index, amount)
	if game.six:
		targets.append_array(game.six.special_options(game, hero, Sym.ATTACK))
	# Only actual attack symbols of the active hero can be diverted.
	# Damage, rescues, and another hero's part of a joint attack are distinct.
	if game.gauntlet.can_spend_special(game, hero, Sym.ATTACK):
		targets.append({"label":"Power-up laden · Spezialangriff", "value":"power_up"})
	if targets.is_empty():
		game.log_msg("Spezialangriff: kein weiteres angreifbares Ziel.")
		return
	var hit := func(kind: String):
		if kind.begins_with("weak/"):
			game.six.contribute(game, kind.get_slice("/", 1), Sym.ATTACK)
			if amount > 1:
				game._add_steps([_attack.bind(game, hero, loc_index, amount-1, single, reward)])
			return
		if kind == "power_up":
			var count := amount if single else 1
			for i in count:
				game.gauntlet.contribute(game, Sym.ATTACK)
			if amount > count:
				game._add_steps([_attack.bind(game, hero, loc_index, amount-count, false, reward)])
			return
		var spent := amount if single else 1
		if kind == "thug" and not single:
			spent = game._person_cost(game.locations[loc_index], Sym.THUG)
		var before: int = game.locations[loc_index].count(Sym.THUG)
		_hit(game, loc_index, kind, spent)
		if kind == "thug" and not reward.is_empty() and game.locations[loc_index].count(Sym.THUG) < before:
			hero.tokens[reward] = int(hero.tokens.get(reward, 0)) + 1
			game.log_msg("  %s erhält einen %s-Marker." % [hero.name, Sym.label(reward)])
		if amount > spent:
			game._add_steps([_attack.bind(game, hero, loc_index, amount - spent, false, reward)])
	game.ask("Spezialangriff · %s" % game.locations[loc_index].name, targets, hit, hero, "option")

static func _remote_attack(game: GameController, p: Dictionary, ctx: Dictionary) -> void:
	var hero: HeroState = ctx.hero
	var options := []
	for i in game.neighbors(hero.location):
		if not _targets(game, i, int(p.amount)).is_empty():
			options.append({"label":game.locations[i].name,"value":i})
	var hit := func(i: int):
		_attack(game, hero, i, int(p.amount), bool(p.get("single", false)))
	if options.is_empty() and can_redirect_attack(game, hero):
		hit.call(game.neighbors(hero.location)[0])
	else:
		game.ask(str(p.get("title", "Photon Blast")) + " · Nachbarort wählen", options, hit, hero, "location")


static func _destinations(game: GameController, hero: HeroState) -> Array:
	var options := []
	for loc in game.locations:
		if loc.index != hero.location and loc.index != game.villain.behaviour.blocked_location(game):
			options.append({"label":loc.name,"value":loc.index})
	return options

static func _energy(game: GameController, p: Dictionary, ctx: Dictionary) -> void:
	var h: HeroState = ctx.hero
	var options := _destinations(game,h)
	options.append({"label":"Hier bleiben","value":h.location})
	var move := func(i: int):
		game.move_hero(h,i)
		_attack(game,h,i,1)
	game.ask(str(p.get("title", "Energy Projection")) + " · Ziel wählen",options,move,h,"location")


## Bonus symbols belong to the current turn, not to the printed storyline strip.
static func _bonus_actions(game: GameController, p: Dictionary, _ctx: Dictionary) -> void:
	var tokens: Dictionary = p.get("tokens", {})
	for key in tokens:
		game.turn.pool[key] = int(game.turn.pool.get(key, 0)) + int(tokens[key])
	if game.gauntlet.ignore_move and not game.turn.get("space_applied", false) and game.turn.pool[Sym.MOVE] > 0:
		game.turn.pool[Sym.MOVE] -= 1
		game.turn["space_applied"] = true
	game.log_msg("  Zusätzliche Aktionen: " + Sym.dict_text(tokens))


static func _other_options(game: GameController, hero: HeroState) -> Array:
	var options := []
	for other in game.heroes:
		if other != hero and not other.ko:
			options.append({"label": other.name, "value": other})
	return options


static func _local_attack(game: GameController, p: Dictionary, ctx: Dictionary) -> void:
	var hero: HeroState = ctx.hero
	_attack(game, hero, hero.location, int(p.get("amount", 1)), bool(p.get("single", false)))


static func _defeat_all_thugs(game: GameController, _p: Dictionary, ctx: Dictionary) -> void:
	var hero: HeroState = ctx.hero
	var steps := []
	for i in game.locations[hero.location].count(Sym.THUG):
		steps.append(game.defeat_thug.bind(hero.location))
	game._add_steps(steps)


static func _anywhere_attack(game: GameController, p: Dictionary, ctx: Dictionary) -> void:
	var hero: HeroState = ctx.hero
	var amount := int(p.get("amount", 1))
	var options := []
	for loc in game.locations:
		if not _targets(game, loc.index, amount).is_empty():
			options.append({"label":loc.name,"value":loc.index})
	var hit := func(i: int):
		_attack(game, hero, i, amount)
	if options.is_empty() and can_redirect_attack(game, hero):
		hit.call(hero.location)
	else:
		game.ask(str(p.get("title","Toony Weapon")) + " · Zielort wählen", options, hit, hero, "location")


static func _draw_to_hand_size(game: GameController, p: Dictionary, ctx: Dictionary) -> void:
	var hero: HeroState = ctx.hero
	var limit := mini(maxi(0, int(p.get("limit", 3)) - hero.hand.size()), hero.deck.size())
	if limit == 0:
		return
	var options := []
	for n in range(limit + 1):
		options.append({"label":"%d Karte(n) ziehen" % n,"value":n})
	var draw := func(n: int):
		var drawn := hero.draw_cards(n)
		game.log_msg("  %s zieht %d Karte(n)." % [hero.name, drawn])
	game.ask("%s · Karten ziehen?" % p.get("title","Regeneration"), options, draw, hero, "option")


## Iron Fist: each attack can choose a fresh target in the allowed area.
static func _split_nearby_attack(game: GameController, p: Dictionary, ctx: Dictionary) -> void:
	var hero: HeroState = ctx.hero
	var indices: Array = [hero.location] + game.neighbors(hero.location)
	_split_attack_step(game, hero, indices, int(p.get("amount", 2)))


static func _split_attack_step(game: GameController, hero: HeroState, indices: Array, amount: int) -> void:
	if amount <= 0 or game.game_over:
		return
	var options := []
	for i in indices:
		for target in _targets(game, i, amount):
			options.append({"label":game.locations[i].name + " · " + str(target.label),"value":{"location":i,"kind":target.value}})
	if game.gauntlet.can_spend_special(game, hero, Sym.ATTACK):
		options.append({"label":"Power-up laden · Spezialangriff","value":{"location":hero.location,"kind":"power_up"}})
	if game.six:
		for opt in game.six.special_options(game, hero, Sym.ATTACK):
			options.append({"label":opt.label,"value":{"location":hero.location,"kind":opt.value}})
	if options.is_empty():
		return
	var hit := func(choice: Dictionary):
		var i := int(choice.location)
		var kind := str(choice.kind)
		var spent := 1
		if kind.begins_with("weak/"):
			game.six.contribute(game, kind.get_slice("/", 1), Sym.ATTACK)
		elif kind == "power_up":
			game.gauntlet.contribute(game, Sym.ATTACK)
		else:
			if kind == "thug":
				spent = game._person_cost(game.locations[i], Sym.THUG)
			_hit(game, i, kind, spent)
		if amount > spent:
			game._add_steps([_split_attack_step.bind(game, hero, indices, amount - spent)])
	game.ask("Spezialangriff · Angriffsziel", options, hit, hero, "option")


## Nova: choose one neighbor, then resolve up to two heroic symbols there.
## Use the same costs and threat/mission operations as ordinary heroic actions.
static func _heroic_targets(game: GameController, hero: HeroState, loc: LocationState, amount: int) -> Array:
	var options := []
	var cost: int = game._person_cost(loc, Sym.CIVILIAN)
	if loc.count(Sym.CIVILIAN) > 0 and cost <= amount:
		options.append({"label":"Zivilist retten","value":"rescue"})
	cost = game._threat_cost(loc, Sym.HEROIC)
	if cost > 0 and cost <= amount:
		options.append({"label":loc.threat.name,"value":"threat"})
	if game.villain.behaviour.heroic_damage() and game.villain.location == loc.index and game.can_damage_villain():
		options.append({"label":"%s 1 Schaden" % game.villain.name,"value":"heroic_hit"})
	if game.villain.hostages > 0 and game.villain.location == loc.index and amount >= 2:
		options.append({"label":"Geisel befreien","value":"hostage"})
	if game.villain.protected_by_location_crises and loc.tokens.is_empty() and game.crisis_tokens.has(loc):
		options.append({"label":"Krise beseitigen","value":"crisis"})
	if game.six:
		options.append_array(game.six.special_options(game, hero, Sym.HEROIC))
	if game.gauntlet.can_spend_special(game, hero, Sym.HEROIC):
		options.append({"label":"Power-up laden","value":"power_up"})
	return options


static func _heroic_at(game: GameController, hero: HeroState, i: int, amount: int) -> void:
	if amount <= 0 or game.game_over:
		return
	var loc: LocationState = game.locations[i]
	var options := _heroic_targets(game, hero, loc, amount)
	var act := func(kind: String):
		var spent := 1
		if kind.begins_with("weak/"):
			game.six.contribute(game, kind.get_slice("/", 1), Sym.HEROIC)
		match kind:
			"rescue":
				spent = game._person_cost(loc, Sym.CIVILIAN)
				game.rescue_civilian(i)
			"threat":
				spent = game._threat_cost(loc, Sym.HEROIC)
				if loc.threat.henchman:
					loc.threat.cleared = true
					game._threat_cleared(loc)
				else:
					var stamp := int(loc.threat.progress[Sym.HEROIC])
					for key in loc.threat.requirements:
						if key == Sym.HEROIC:
							break
						stamp += int(loc.threat.requirements[key])
					var done: bool = game.contribute_threat(loc, Sym.HEROIC)
					if game.comic_animations:
						game.cue({"kind":"heroic_drop","location":i,"stamp":stamp,"cleared":done,"symbol":Sym.HEROIC})
					if done:
						game._threat_cleared(loc)
			"heroic_hit":
				game.damage_villain(1)
			"hostage":
				spent = 2
				game.villain.hostages -= 1
				game._record_rescue_civilian(i, -1)
			"crisis":
				game.remove_crisis(loc)
			"power_up":
				game.gauntlet.contribute(game, Sym.HEROIC)
		if amount > spent:
			game._add_steps([_heroic_at.bind(game, hero, i, amount - spent)])
	game.ask("Spezialeffekt · Heldentat in " + loc.name, options, act, hero, "option")


static func _one_move(game: GameController, hero: HeroState) -> void:
	var options := [{"label":"Nicht bewegen","value":-1}]
	if not game.locations[hero.location].has_passive("entangling_trap"):
		for i in game.neighbors(hero.location):
			if i != game.villain.behaviour.blocked_location(game):
				options.append({"label":game.locations[i].name,"value":i})
	if game.gauntlet.can_spend_special(game, hero, Sym.MOVE):
		options.append({"label":"Power-up laden","value":-2})
	if game.six:
		options.append_array(game.six.special_options(game, hero, Sym.MOVE))
	var choose := func(i: Variant):
		if i is String:
			game.six.contribute(game, i.get_slice("/", 1), Sym.MOVE)
		elif i >= 0:
			game.move_hero(hero, i)
		elif i == -2:
			game.gauntlet.contribute(game, Sym.MOVE)
	game.ask("Strafing Run · Bewegung", options, choose, hero, "option" if game.six else "location")


static func _reveal_top_plan(game: GameController, title: String) -> MasterPlanCard:
	if game.villain.deck.is_empty():
		game.log_msg("  Keine Masterplan-Karte im Deck.")
		return null
	var card: MasterPlanCard = game.villain.deck.cards[0]
	game.log_msg("  %s · %s" % [title, card.describe()])
	game.cue({"kind":"effect","title":title,"location":game.villain.location,"message":card.describe(),"art":card.art,"trigger":"special"})
	return card


## Continuous card effects are applied when the card enters the Storyline.
static func _turn_ability(game: GameController, p: Dictionary, _ctx: Dictionary) -> void:
	var flag := str(p.get("flag", ""))
	if flag in ["speed_rescue","speed_fight","speed_passengers","radar_sense","rescue_move_reward","thug_move_reward"]:
		game.turn[flag] = true
		game.turn["entered_locations"] = []


static func on_hero_moved(game: GameController, hero: HeroState, origin: int, destination: int) -> void:
	if game.phase != game.Phase.HERO_ACTIONS or hero != game.active_hero() or origin == destination:
		return
	if game.turn.get("speed_passengers", false):
		var others: Array = game.heroes.filter(func(h): return h != hero and not h.eliminated and h.location == origin)
		game._add_steps([_speed_passengers.bind(game, hero, others, destination)])
	var visited: Array = game.turn.get("entered_locations", [])
	if destination in visited:
		return
	if game.turn.get("radar_sense", false):
		visited.append(destination)
		game.turn["entered_locations"] = visited
		game._add_steps([_radar_reward.bind(game, hero)])
	elif game.turn.get("speed_rescue", false) or game.turn.get("speed_fight", false):
		var token := Sym.CIVILIAN if game.turn.get("speed_rescue", false) else Sym.THUG
		if game.locations[destination].count(token) > 0:
			visited.append(destination)
			game.turn["entered_locations"] = visited
			game._add_steps([_speed_reward.bind(game, hero, destination, token)])


static func _radar_reward(game: GameController, hero: HeroState) -> void:
	var gain := func(symbol: String):
		hero.tokens[symbol] += 1
		game.log_msg("  Radar Sense · " + Sym.label(symbol) + "-Marker erhalten.")
	game.ask("Radar Sense · Marker wählen", [{"label":"Heldentat","value":Sym.HEROIC},{"label":"Angriff","value":Sym.ATTACK}], gain, hero, "option")


static func _speed_reward(game: GameController, hero: HeroState, destination: int, token: String) -> void:
	var rescue := token == Sym.CIVILIAN
	var verb := "Zivilist retten" if rescue else "Handlanger besiegen"
	var choose := func(yes: bool):
		if yes:
			if rescue:
				game.rescue_civilian(destination)
			else:
				game.defeat_thug(destination)
	game.ask("Quicksilver · " + game.locations[destination].name, [{"label":verb,"value":true},{"label":"Überspringen","value":false}], choose, hero, "option")


static func _speed_passengers(game: GameController, hero: HeroState, others: Array, destination: int) -> void:
	if others.is_empty():
		return
	var passenger: HeroState = others.pop_front()
	var take := func(yes: bool):
		if yes:
			game.move_hero(passenger, destination)
		_speed_passengers(game, hero, others, destination)
	game.ask("Superhuman Speed · %s mitnehmen?" % passenger.name, [{"label":"Mitnehmen","value":true},{"label":"Hier lassen","value":false}], take, hero, "option")


# Count only symbols supplied by the two current Storyline entries. A swap
# changes those symbols, not tokens or other bonuses already in the pool.
static func _shared_symbols(game: GameController) -> Array:
	if game.turn.is_empty() or not game.turn.has("entry"):
		return []
	var index: int = game.storyline.find(game.turn.entry)
	if index < 0:
		return []
	var symbols: Array = game.story_symbols(game.turn.entry)
	if not game.turn.get("no_sharing", false):
		symbols.append_array(game.story_symbols(game.previous_hero_entry(index)))
	return symbols


static func _swap_hand_story(game: GameController, hero: HeroState, title: String, allow_facedown: bool) -> void:
	if hero.ko or hero.eliminated or hero.hand.is_empty():
		return
	var stories := []
	for i in game.storyline.size():
		var entry: Dictionary = game.storyline[i]
		if entry.get("hero") == hero and (allow_facedown or not entry.get("facedown", false)):
			var label: String = "Verdeckte Karte" if entry.get("facedown", false) else entry.card.name
			stories.append({"label":"#%d · %s" % [i+1,label],"value":i})
	if stories.is_empty():
		return
	stories.append({"label":"Nicht tauschen","value":-1})
	var choose_story := func(story_index: int):
		if story_index < 0:
			return
		var hands := []
		for i in hero.hand.size():
			var card: HeroCard = hero.hand[i]
			hands.append({"label":card.name + " · " + Sym.list_text(card.symbols),"value":i,"card_index":i})
		hands.append({"label":"Nicht tauschen","value":-1})
		var choose_hand := func(hand_index: int):
			if hand_index < 0:
				return
			var before: Array = _shared_symbols(game)
			var entry: Dictionary = game.storyline[story_index]
			var old: HeroCard = entry.card
			entry.card = hero.hand[hand_index]
			hero.hand[hand_index] = old
			if is_same(entry, game.turn.get("entry", {})):
				game.turn.card = entry.card
			var after: Array = _shared_symbols(game)
			if game.turn.has("pool"):
				for symbol in Sym.ALL:
					var delta: int = after.count(symbol) - before.count(symbol)
					game.turn.pool[symbol] = maxi(0, int(game.turn.pool.get(symbol, 0)) + delta)
			game.log_msg("  %s · %s tauscht eine Handkarte mit der Storyline." % [title,hero.name])
		game.ask(title + " · Handkarte wählen", hands, choose_hand, hero, "option")
	game.ask(title + " · Storyline-Karte wählen", stories, choose_story, hero, "option")


# Shuffle only real plans; Infinity Stone marker positions stay fixed.


static func _neutron_targets(game: GameController, hero: HeroState) -> Array:
	var loc: LocationState = game.locations[hero.location]
	var options := []
	if game.six:
		for m in game.six.at(hero.location, true):
			if m.health > 1:
				options.append({"label":m.name,"value":"six/" + m.id})
	if game.villain.location == hero.location and game.can_damage_villain() and game.villain.health > 1:
		options.append({"label":game.villain.name,"value":"villain"})
	if game.can_hit_henchman(loc) and loc.threat.remaining_health() > 1:
		options.append({"label":loc.threat.name,"value":"henchman"})
	return options


