class_name HeroEffects
extends RefCounted

static func register_into(library: EffectLibrary) -> void:
	library.register("give_other_wild", _give_other_wild)
	library.register("remote_attack", _remote_attack)
	library.register("hulk_smash", _hulk_smash)
	library.register("grow_attack", _grow)
	library.register("wings", _wings)
	library.register("energy_projection", _energy)
	library.register("quantum_leap", _quantum)
	library.register("bonus_actions", _bonus_actions)
	library.register("move_other_adjacent", _move_other_adjacent)
	library.register("joint_attack", _joint_attack)
	library.register("rocket_tinker", _rocket_tinker)
	library.register("rocket_senses", _rocket_senses)
	library.register("gamora_token_bonus", _gamora_token_bonus)
	library.register("give_other_token", _give_other_token)
	library.register("local_attack", _local_attack)
	library.register("swap_threats", _swap_threats)
	library.register("defeat_all_thugs", _defeat_all_thugs)
	library.register("kronan_fighter", _kronan_fighter)
	library.register("young_genius", _young_genius)
	library.register("delay_villain", _delay_villain)
	library.register("great_power", _great_power)
	library.register("great_responsibility", _great_responsibility)
	library.register("toony_web", _toony_web)
	library.register("toony_essence", _toony_essence)
	library.register("anywhere_attack", _anywhere_attack)
	library.register("draw_to_hand_size", _draw_to_hand_size)
	library.register("revenge", _revenge)
	library.register("split_nearby_attack", _split_nearby_attack)
	library.register("double_previous_attack", _double_previous_attack)
	library.register("transformation", _transformation)
	library.register("adjacent_heroic", _adjacent_heroic)
	library.register("evolving_intellect", _evolving_intellect)
	library.register("solar_gem_blast", _solar_gem_blast)
	library.register("ninja_training", _ninja_training)
	library.register("sai", _sai)
	library.register("turncoat", _turncoat)
	library.register("yaka_whirlwind", _yaka_whirlwind)
	library.register("hand_strength", _hand_strength)
	library.register("attack_each_thug", _attack_each_thug)
	library.register("supernatural_awareness", _supernatural_awareness)
	library.register("strafing_run", _strafing_run)
	library.register("poison_blast", _poison_blast)
	library.register("squirrel_army", _squirrel_army)
	library.register("night_vision", _night_vision)
	library.register("common_sense", _common_sense)
	library.register("expert_detective", _expert_detective)
	library.register("private_investigator", _private_investigator)
	library.register("turn_ability", _turn_ability)
	library.register("hunter_skills", _hunter_skills)
	library.register("cat_instincts", _cat_instincts)
	library.register("cat_luck", _cat_luck)
	library.register("quantum_magic", _quantum_magic)
	library.register("immortality", _immortality)
	library.register("avatar_of_life", _avatar_of_life)
	library.register("dora_milaje", _dora_milaje)
	library.register("peek_own_deck", _peek_own_deck)
	library.register("spymaster", _spymaster)
	library.register("psionic_field", _psionic_field)
	library.register("chaos_magic", _chaos_magic)
	library.register("book_vishanti", _book_vishanti)
	library.register("cloak_levitation", _cloak_levitation)
	library.register("eye_agamotto", _eye_agamotto)
	library.register("orb_agamotto", _orb_agamotto)
	library.register("electroshock_batons", _electroshock_batons)
	library.register("image_projection", _image_projection)
	library.register("astral_projection", _astral_projection)
	library.register("empathic_manipulation", _empathic_manipulation)
	library.register("elongation", _elongation)
	library.register("appearance_alteration", _appearance_alteration)
	library.register("morphogenetics", _morphogenetics)
	library.register("master_marksman", _master_marksman)
	library.register("longshot", _longshot)
	library.register("martial_artist", _martial_artist)
	library.register("special_ops_training", _special_ops_training)
	library.register("heavy_firepower", _heavy_firepower)
	library.register("precision_shot", _precision_shot)
	library.register("director_of_shield", _director_of_shield)
	library.register("neutron_disintegrator", _neutron_disintegrator)
	library.register("nice_duck", _nice_duck)
	library.register("khonshu_power", _khonshu_power)
	library.register("moon_knight_suit", _moon_knight_suit)
	library.register("reshuffle_hand", _reshuffle_hand)
	library.register("lyla_assistance", _lyla_assistance)
	library.register("enhanced_senses", _enhanced_senses)
	library.register("claws_2099", _claws_2099)

static func unavailable_reason(game: GameController, card: HeroCard, hero: HeroState) -> String:
	for effect in card.special_effects:
		if effect.get("op") in ["local_attack","great_power","anywhere_attack","remote_attack"] and game.gauntlet.can_spend_special(game, hero, Sym.ATTACK):
			continue
		match str(effect.get("op", "")):
			"give_other_wild", "give_other_token", "move_other_adjacent":
				if not game.heroes.any(func(h): return h != hero and not h.ko):
					return "Kein anderer aktiver Held verfügbar."
			"swap_threats":
				if game.locations.filter(func(l): return l.has_active_threat()).size() < 2:
					return "Es sind weniger als zwei Bedrohungen im Spiel."
			"delay_villain":
				if not game.villain.in_play or hero.location != game.villain.location:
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


static func _give_other_wild(game: GameController, _p: Dictionary, ctx: Dictionary) -> void:
	var options := []
	for h in game.heroes:
		if h != ctx.hero and not h.ko:
			options.append({"label":h.name,"value":h})
	var give := func(h):
		h.tokens[Sym.WILD] += 1
		game.log_msg("%s erhält einen Joker-Marker." % h.name)
	game.ask("Leadership · Wer erhält einen Joker?", options, give, ctx.hero, "hero")

static func _targets(game: GameController, loc_index: int, damage: int) -> Array:
	var loc: LocationState = game.locations[loc_index]
	var options := []
	if loc.count(Sym.THUG) > 0 and damage >= game._person_cost(loc, Sym.THUG):
		options.append({"label":"Handlanger","value":"thug"})
	if game.can_hit_henchman(loc):
		options.append({"label":loc.threat.name,"value":"henchman"})
	if game.villain.location == loc_index and game.can_damage_villain():
		options.append({"label":game.villain.name,"value":"villain"})
	return options

static func _hit(game: GameController, loc_index: int, kind: String, amount: int) -> void:
	var loc: LocationState = game.locations[loc_index]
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

static func _attack(game: GameController, hero: HeroState, loc_index: int, amount: int, single: bool = false, reward: String = "") -> void:
	if amount <= 0 or game.game_over:
		return
	var targets := _targets(game, loc_index, amount)
	# Only actual attack symbols of the active hero can be diverted.
	# Damage, rescues, and another hero's part of a joint attack are distinct.
	if game.gauntlet.can_spend_special(game, hero, Sym.ATTACK):
		targets.append({"label":"Power-up laden · Spezialangriff", "value":"power_up"})
	if targets.is_empty():
		game.log_msg("Spezialangriff: kein weiteres angreifbares Ziel.")
		return
	var hit := func(kind: String):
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
	if options.is_empty() and game.gauntlet.can_spend_special(game, hero, Sym.ATTACK):
		hit.call(game.neighbors(hero.location)[0])
	else:
		game.ask(str(p.get("title", "Photon Blast")) + " · Nachbarort wählen", options, hit, hero, "location")

static func _hulk_smash(game: GameController, _p: Dictionary, ctx: Dictionary) -> void:
	var hero: HeroState = ctx.hero
	var i := hero.location
	var loc: LocationState = game.locations[i]
	for n in loc.count(Sym.CIVILIAN):
		loc.remove_token(Sym.CIVILIAN)
	var steps := []
	for n in loc.count(Sym.THUG):
		steps.append(_hit.bind(game,i,"thug",1))
	if game.can_hit_henchman(loc):
		steps.append(_hit.bind(game,i,"henchman",1))
	for other in game.heroes:
		if other != hero and not other.ko and other.location == i:
			steps.append(game.damage_hero.bind(other,1))
	if game.villain.location == i and game.can_damage_villain():
		steps.append(_hit.bind(game,i,"villain",1))
	game._add_steps(steps)

static func _grow(game: GameController, _p: Dictionary, ctx: Dictionary) -> void:
	var h: HeroState = ctx.hero
	var options := []
	for i in game.neighbors(h.location):
		options.append({"label":game.locations[i].name,"value":i})
	if game.gauntlet.can_spend_special(game, h, Sym.MOVE):
		options.append({"label":"Bewegung fürs Power-up ausgeben", "value":-1})
	var move := func(i: int):
		if i == -1:
			game.gauntlet.contribute(game, Sym.MOVE)
		else:
			game.move_hero(h,i)
		game._add_steps([_attack.bind(game,h,h.location,3,true)])
	game.ask("Grow · Bewege dich und greife an",options,move,h,"location")

static func _destinations(game: GameController, hero: HeroState) -> Array:
	var options := []
	for loc in game.locations:
		if loc.index != hero.location:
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

static func _wings(game: GameController, _p: Dictionary, ctx: Dictionary) -> void:
	var h: HeroState = ctx.hero
	var origin := h.location
	var options := _destinations(game,h)
	options.append({"label":"Nicht bewegen","value":origin})
	var move := func(i: int):
		if i == origin:
			return
		var others: Array = game.heroes.filter(func(other): return other != h and not other.ko and other.location == origin)
		game.move_hero(h,i)
		_wings_passengers(game,h,others,i)
	game.ask("Wings · Ziel wählen",options,move,h,"location")

static func _wings_passengers(game: GameController, hero: HeroState, others: Array, destination: int) -> void:
	if others.is_empty():
		return
	var passenger: HeroState = others.pop_front()
	var take := func(yes: bool):
		if yes:
			game.move_hero(passenger,destination)
		_wings_passengers(game,hero,others,destination)
	game.ask("Wings · %s mitnehmen?" % passenger.name,[{"label":"Mitnehmen","value":true},{"label":"Hier lassen","value":false}],take,hero,"option")

static func _quantum(game: GameController, _p: Dictionary, ctx: Dictionary) -> void:
	var h: HeroState = ctx.hero
	var last: int = game.storyline.size()-1
	var options := []
	for i in last:
		var entry: Dictionary = game.storyline[i]
		if entry.get("hero") == h and not entry.get("facedown", false):
			options.append({"label":"#%d · %s" % [i+1,entry.card.name],"value":i})
	var swap := func(i: int):
		var replacement: HeroCard = game.storyline[i].card
		var previous: Dictionary = game.storyline[i]
		game.storyline[i] = game.storyline[last]
		game.storyline[last] = previous
		game.turn.entry = previous
		game.turn.card = replacement
		var pool := {Sym.MOVE:0,Sym.ATTACK:0,Sym.HEROIC:0,Sym.WILD:0}
		for sym in game.story_symbols(previous):
			pool[sym] += 1
		var prev: Dictionary = game.previous_hero_entry(last)
		if not game.turn.get("no_sharing", false) and not prev.is_empty():
			for sym in game.story_symbols(prev):
				pool[sym] += 1
		for sym in game.turn.pool_spent:
			pool[sym] = maxi(0,pool[sym]-int(game.turn.pool_spent[sym]))
		if game.gauntlet.finale:
			for power in game.gauntlet.powers:
				if game.gauntlet.triggered.has(int(power.id)):
					pool[power.gain] += 1
			if game.gauntlet.ignore_move and pool[Sym.MOVE] > 0:
				pool[Sym.MOVE] -= 1
				game.turn["space_applied"] = true
		game.turn.pool = pool
		game.turn.special_used = not replacement.has_special()
	game.ask("Quantum Leap · Eigene Storyline-Karte wählen",options,swap,h,"storyline")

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


static func _move_other_adjacent(game: GameController, _p: Dictionary, ctx: Dictionary) -> void:
	var hero: HeroState = ctx.hero
	var choose := func(other: HeroState):
		var options := []
		for i in game.neighbors(other.location):
			options.append({"label": game.locations[i].name, "value": i})
		game.ask("I Am Groot? · Zielort", options, func(i: int): game.move_hero(other, i), hero, "location")
	game.ask("I Am Groot? · Anderen Helden wählen", _other_options(game, hero), choose, hero, "hero")


static func _joint_attack(game: GameController, _p: Dictionary, ctx: Dictionary) -> void:
	var hero: HeroState = ctx.hero
	var options := _other_options(game, hero)
	if options.is_empty():
		_attack(game, hero, hero.location, 1)
		return
	var choose := func(other: HeroState):
		game._add_steps([_attack.bind(game, hero, hero.location, 1), _attack.bind(game, other, other.location, 1)])
	game.ask("I Am Groot! · Mitstreiter wählen", options, choose, hero, "hero")


static func _rocket_tinker(game: GameController, _p: Dictionary, ctx: Dictionary) -> void:
	var hero: HeroState = ctx.hero
	var choose := func(double_use: bool):
		if double_use:
			game.turn["double_tokens"] = true
			game.log_msg("  Aktionsmarker können in diesem Zug zweimal genutzt werden.")
		else:
			hero.tokens[Sym.WILD] += 1
			game.log_msg("  Rocket erhält einen Joker-Marker.")
	game.ask("Master Tinkerer", [{"label":"Joker-Marker erhalten","value":false},{"label":"Aktionsmarker zweimal nutzen","value":true}], choose, hero, "option")


static func _rocket_senses(game: GameController, _p: Dictionary, ctx: Dictionary) -> void:
	var hero: HeroState = ctx.hero
	var choose := func(convert: bool):
		if convert:
			_convert_rocket_tokens(game, hero)
		else:
			hero.tokens[Sym.WILD] += 1
			game.log_msg("  Rocket erhält einen Joker-Marker.")
	game.ask("Raccoon Senses", [{"label":"Joker-Marker erhalten","value":false},{"label":"Aktionsmarker umwandeln","value":true}], choose, hero, "option")


static func _convert_rocket_tokens(game: GameController, hero: HeroState) -> void:
	var options := [{"label":"Fertig","value":""}]
	for sym in Sym.ACTIONS:
		if int(hero.tokens.get(sym, 0)) > 0:
			options.append({"label": Sym.label(sym) + " in Joker umwandeln","value":sym})
	var convert := func(sym: String):
		if sym.is_empty():
			return
		hero.tokens[sym] -= 1
		hero.tokens[Sym.WILD] += 1
		game.log_msg("  Rocket wandelt einen Aktionsmarker in einen Joker um.")
		_convert_rocket_tokens(game, hero)
	game.ask("Raccoon Senses · Marker wählen", options, convert, hero, "option")

static func _gamora_token_bonus(game: GameController, _p: Dictionary, _ctx: Dictionary) -> void:
	if game.turn.get("gamora_bonus", false):
		return
	game.turn["gamora_bonus"] = true
	var spent: Dictionary = game.turn.get("token_spent", {})
	game.turn.pool[Sym.ATTACK] += int(spent.get(Sym.ATTACK, 0)) + int(spent.get(Sym.WILD, 0))
	game.log_msg("  Gamora erhält für verbrauchte Angriffs- und Joker-Marker zusätzliche Angriffsaktionen.")


static func _give_other_token(game: GameController, _p: Dictionary, ctx: Dictionary) -> void:
	var hero: HeroState = ctx.hero
	var options := []
	for sym in Sym.ACTIONS:
		options.append({"label":Sym.label(sym),"value":sym})
	var choose_symbol := func(sym: String):
		var give := func(other: HeroState):
			other.tokens[sym] += 1
			game.log_msg("  %s erhält einen %s-Marker." % [other.name, Sym.label(sym)])
		game.ask("Problem Solver · Wer erhält den Marker?", _other_options(game, hero), give, hero, "hero")
	game.ask("Problem Solver · Markertyp wählen", options, choose_symbol, hero, "option")


static func _local_attack(game: GameController, p: Dictionary, ctx: Dictionary) -> void:
	var hero: HeroState = ctx.hero
	_attack(game, hero, hero.location, int(p.get("amount", 1)), bool(p.get("single", false)))

static func _swap_threats(game: GameController, _p: Dictionary, ctx: Dictionary) -> void:
	var hero: HeroState = ctx.hero
	var options := []
	for loc in game.locations:
		if loc.has_active_threat():
			options.append({"label": loc.name + " · " + loc.threat.name, "value": loc.index})
	var first := func(a: int):
		var rest := options.filter(func(o): return o.value != a)
		var second := func(b: int):
			var saved: ThreatCard = game.locations[a].threat
			game.locations[a].threat = game.locations[b].threat
			game.locations[b].threat = saved
			game.locations[a].convert_civilians()
			game.locations[b].convert_civilians()
			game.log_msg("  Bedrohungen in %s und %s getauscht." % [game.locations[a].name, game.locations[b].name])
		game.ask("Webweaver · Zweite Bedrohung", rest, second, hero, "location")
	game.ask("Webweaver · Erste Bedrohung", options, first, hero, "location")


static func _defeat_all_thugs(game: GameController, _p: Dictionary, ctx: Dictionary) -> void:
	var hero: HeroState = ctx.hero
	var steps := []
	for i in game.locations[hero.location].count(Sym.THUG):
		steps.append(game.defeat_thug.bind(hero.location))
	game._add_steps(steps)


static func _kronan_fighter(game: GameController, _p: Dictionary, ctx: Dictionary) -> void:
	var hero: HeroState = ctx.hero
	var options := []
	if not _targets(game, hero.location, 2).is_empty() or game.gauntlet.can_spend_special(game, hero, Sym.ATTACK):
		options.append({"label":"Zwei Angriffe hier","value":false})
	for i in game.neighbors(hero.location):
		if not _targets(game, i, 1).is_empty():
			options.append({"label":"Je ein Angriff an beiden Nachbarorten","value":true})
			break
	var choose := func(adjacent: bool):
		if adjacent:
			var steps := []
			for i in game.neighbors(hero.location):
				steps.append(_attack.bind(game, hero, i, 1))
			game._add_steps(steps)
		else:
			_attack(game, hero, hero.location, 2)
	game.ask("Kronan Fighter", options, choose, hero, "option")


static func _young_genius(game: GameController, _p: Dictionary, ctx: Dictionary) -> void:
	var hero: HeroState = ctx.hero
	var options := []
	for other in game.heroes:
		if not other.ko:
			options.append({"label":other.name,"value":other})
	var give := func(other: HeroState):
		other.tokens[Sym.WILD] += 1
		game.log_msg("  %s erhält einen Joker-Marker." % other.name)
		var limit := mini(maxi(0, 3 - other.hand.size()), other.deck.size())
		if limit == 0:
			return
		var draw_options := []
		for n in range(limit + 1):
			draw_options.append({"label":"%d Karte(n) ziehen" % n,"value":n})
		var draw := func(n: int):
			var drawn := other.draw_cards(n)
			game.log_msg("  %s zieht %d Karte(n)." % [other.name, drawn])
		game.ask("Young Genius · Karten ziehen?", draw_options, draw, other, "option")
	game.ask("Young Genius · Empfänger wählen", options, give, hero, "hero")


static func _delay_villain(game: GameController, _p: Dictionary, ctx: Dictionary) -> void:
	var hero: HeroState = ctx.hero
	if game.villain.in_play and hero.location == game.villain.location:
		game.villain_delay += 1
		game.log_msg("  Der nächste Schurkenzug wird um eine Heldenkarte verzögert.")

static func _great_power(game: GameController, _p: Dictionary, ctx: Dictionary) -> void:
	var hero: HeroState = ctx.hero
	_attack(game, hero, hero.location, 3, false, Sym.HEROIC)


static func _great_responsibility(game: GameController, _p: Dictionary, ctx: Dictionary) -> void:
	var hero: HeroState = ctx.hero
	var options := []
	var limit := mini(3, game.locations[hero.location].count(Sym.CIVILIAN))
	for n in range(1, limit + 1):
		options.append({"label":"%d Zivilist(en) retten" % n,"value":n})
	var rescue := func(n: int):
		var steps := []
		for i in n:
			steps.append(_rescue_reward.bind(game, hero, hero.location))
		game._add_steps(steps)
	game.ask("Great Responsibility", options, rescue, hero, "option")


static func _rescue_reward(game: GameController, hero: HeroState, location: int) -> void:
	if game.locations[location].count(Sym.CIVILIAN) > 0:
		game.rescue_civilian(location)
		hero.tokens[Sym.ATTACK] += 1
		game.log_msg("  %s erhält einen Angriffsmarker." % hero.name)


static func _toony_web(game: GameController, _p: Dictionary, _ctx: Dictionary) -> void:
	game.turn["toony_web"] = true
	game.log_msg("  Toony Web ist für das Zugende vorbereitet.")


static func _toony_essence(game: GameController, _p: Dictionary, ctx: Dictionary) -> void:
	var hero: HeroState = ctx.hero
	hero.protect_last_card = true
	game.log_msg("  %s kann seine letzte Handkarte nicht durch Zwang verlieren." % hero.name)


static func _anywhere_attack(game: GameController, p: Dictionary, ctx: Dictionary) -> void:
	var hero: HeroState = ctx.hero
	var amount := int(p.get("amount", 1))
	var options := []
	for loc in game.locations:
		if not _targets(game, loc.index, amount).is_empty():
			options.append({"label":loc.name,"value":loc.index})
	var hit := func(i: int):
		_attack(game, hero, i, amount)
	if options.is_empty() and game.gauntlet.can_spend_special(game, hero, Sym.ATTACK):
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
	game.ask("Regeneration · Karten ziehen?", options, draw, hero, "option")


## Drax: select the next location with an enemy, not the next attackable enemy.
static func _revenge(game: GameController, _p: Dictionary, ctx: Dictionary) -> void:
	var hero: HeroState = ctx.hero
	for offset in range(1, game.locations.size() + 1):
		var i: int = (hero.location + offset) % game.locations.size()
		var loc: LocationState = game.locations[i]
		if loc.count(Sym.THUG) > 0 or (loc.has_active_threat() and loc.threat.henchman) or (game.villain.in_play and game.villain.location == i):
			if i != hero.location:
				game.move_hero(hero, i)
			_attack(game, hero, i, 1)
			return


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
	if options.is_empty():
		return
	var hit := func(choice: Dictionary):
		var i := int(choice.location)
		var kind := str(choice.kind)
		var spent := 1
		if kind == "power_up":
			game.gauntlet.contribute(game, Sym.ATTACK)
		else:
			if kind == "thug":
				spent = game._person_cost(game.locations[i], Sym.THUG)
			_hit(game, i, kind, spent)
		if amount > spent:
			game._add_steps([_split_attack_step.bind(game, hero, indices, amount - spent)])
	game.ask("Spezialangriff · Angriffsziel", options, hit, hero, "option")


static func _double_previous_attack(game: GameController, _p: Dictionary, ctx: Dictionary) -> void:
	var previous: Dictionary = game.previous_hero_entry(game.storyline.size() - 1)
	var symbols: Array = game.story_symbols(previous)
	var extra := symbols.count(Sym.ATTACK)
	if extra > 0:
		_bonus_actions(game, {"tokens":{Sym.ATTACK:extra}}, ctx)


static func _transformation(game: GameController, _p: Dictionary, ctx: Dictionary) -> void:
	var amount := 1
	for entry in game.storyline:
		if entry.get("type") == "hero" and not entry.get("facedown", false):
			var card: HeroCard = entry.card
			if card.name == "Transformation":
				amount += 1
	_bonus_actions(game, {"tokens":{Sym.ATTACK:amount}}, ctx)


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
	if game.villain.hostages > 0 and game.villain.location == loc.index and amount >= 2:
		options.append({"label":"Geisel befreien","value":"hostage"})
	if game.villain.protected_by_location_crises and loc.tokens.is_empty() and game.crisis_tokens.has(loc):
		options.append({"label":"Krise beseitigen","value":"crisis"})
	if game.gauntlet.can_spend_special(game, hero, Sym.HEROIC):
		options.append({"label":"Power-up laden","value":"power_up"})
	return options


static func _adjacent_heroic(game: GameController, p: Dictionary, ctx: Dictionary) -> void:
	var hero: HeroState = ctx.hero
	var amount := int(p.get("amount", 2))
	var options := []
	for i in game.neighbors(hero.location):
		if not _heroic_targets(game, hero, game.locations[i], amount).is_empty():
			options.append({"label":game.locations[i].name,"value":i})
	var choose := func(i: int):
		_heroic_at(game, hero, i, amount)
	game.ask("I Am the Help · Nachbarort", options, choose, hero, "location")


static func _heroic_at(game: GameController, hero: HeroState, i: int, amount: int) -> void:
	if amount <= 0 or game.game_over:
		return
	var loc: LocationState = game.locations[i]
	var options := _heroic_targets(game, hero, loc, amount)
	var act := func(kind: String):
		var spent := 1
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


static func _evolving_intellect(game: GameController, _p: Dictionary, ctx: Dictionary) -> void:
	var hero: HeroState = ctx.hero
	var amount := 0
	for loc in game.locations:
		if loc.free_slots() <= 0:
			amount += 1
	hero.tokens[Sym.WILD] += amount
	game.log_msg("  Vision erhält %d Joker-Marker." % amount)


static func _solar_amount(game: GameController) -> int:
	var amount := 0
	var seen := 0
	for i in range(game.storyline.size() - 1, -1, -1):
		var entry: Dictionary = game.storyline[i]
		if entry.get("type") != "hero":
			continue
		var symbols: Array = game.story_symbols(entry)
		amount += symbols.count(Sym.ATTACK)
		seen += 1
		if seen == 4:
			break
	return amount


static func _solar_gem_blast(game: GameController, _p: Dictionary, ctx: Dictionary) -> void:
	var hero: HeroState = ctx.hero
	var amount := _solar_amount(game)
	if amount <= 0:
		return
	var targets := _targets(game, hero.location, amount)
	game.ask("Solar Gem Blast · Einzelziel", targets, func(kind: String): _hit(game, hero.location, kind, amount), hero, "option")


static func _ninja_training(game: GameController, _p: Dictionary, ctx: Dictionary) -> void:
	var hero: HeroState = ctx.hero
	var choose := func(protect: bool):
		if protect:
			hero.invulnerable = true
			game.log_msg("  Elektra ist bis zu ihrem nächsten Zug unverwundbar.")
		else:
			_bonus_actions(game, {"tokens":{Sym.ATTACK:2}}, ctx)
	game.ask("Ninja Training", [{"label":"Zwei zusätzliche Angriffe","value":false},{"label":"Unverwundbar werden","value":true}], choose, hero, "option")


static func _sai(game: GameController, _p: Dictionary, ctx: Dictionary) -> void:
	var hero: HeroState = ctx.hero
	var steps := []
	for i in game.neighbors(hero.location):
		steps.append(_attack.bind(game, hero, i, 1))
	game._add_steps(steps)


static func _turncoat(game: GameController, _p: Dictionary, ctx: Dictionary) -> void:
	var hero: HeroState = ctx.hero
	var loc: LocationState = game.locations[hero.location]
	var swap := func(yes: bool):
		if not yes:
			return
		for i in loc.tokens.size():
			match loc.tokens[i]:
				Sym.THUG:
					loc.tokens[i] = Sym.CIVILIAN
				Sym.CIVILIAN:
					loc.tokens[i] = Sym.THUG
		loc.convert_civilians()
		game.log_msg("  Yondu tauscht Zivilisten und Handlanger an seinem Ort.")
	game.ask("Turncoat", [{"label":"Alle austauschen","value":true},{"label":"Nicht austauschen","value":false}], swap, hero, "option")


static func _yaka_whirlwind(game: GameController, _p: Dictionary, ctx: Dictionary) -> void:
	var hero: HeroState = ctx.hero
	_whirlwind_step(game, hero.location)


static func _whirlwind_step(game: GameController, i: int) -> void:
	if game.game_over or game.locations.is_empty():
		return
	var loc: LocationState = game.locations[i]
	var before := loc.count(Sym.THUG)
	if before <= 0:
		return
	game.defeat_thug(i)
	if loc.count(Sym.THUG) < before:
		var next: int = (i + 1) % game.locations.size()
		game._add_steps([_whirlwind_step.bind(game, next)])


static func _hand_strength(game: GameController, _p: Dictionary, ctx: Dictionary) -> void:
	var hero: HeroState = ctx.hero
	_bonus_actions(game, {"tokens":{Sym.ATTACK:hero.hand.size()}}, ctx)


static func _attack_each_thug(game: GameController, p: Dictionary, ctx: Dictionary) -> void:
	var hero: HeroState = ctx.hero
	var loc: LocationState = game.locations[hero.location]
	var amount := int(p.get("amount", 2))
	if game._person_cost(loc, Sym.THUG) > amount:
		return
	var steps := []
	for i in loc.count(Sym.THUG):
		steps.append(game.defeat_thug.bind(loc.index))
	game._add_steps(steps)


static func _supernatural_awareness(game: GameController, _p: Dictionary, ctx: Dictionary) -> void:
	var hero: HeroState = ctx.hero
	game._add_steps([
		_attack.bind(game, hero, hero.location, 1),
		_heroic_at.bind(game, hero, hero.location, 1),
		_draw_one.bind(game, hero)
	])


static func _draw_one(game: GameController, hero: HeroState) -> void:
	var drawn := hero.draw_cards(1)
	game.log_msg("  %s zieht %d Karte(n)." % [hero.name, drawn])


static func _strafing_run(game: GameController, _p: Dictionary, ctx: Dictionary) -> void:
	var hero: HeroState = ctx.hero
	game._add_steps([_attack.bind(game, hero, hero.location, 2), _one_move.bind(game, hero)])


static func _one_move(game: GameController, hero: HeroState) -> void:
	var options := [{"label":"Nicht bewegen","value":-1}]
	if not game.locations[hero.location].has_passive("entangling_trap"):
		for i in game.neighbors(hero.location):
			options.append({"label":game.locations[i].name,"value":i})
	if game.gauntlet.can_spend_special(game, hero, Sym.MOVE):
		options.append({"label":"Power-up laden","value":-2})
	var choose := func(i: int):
		if i >= 0:
			game.move_hero(hero, i)
		elif i == -2:
			game.gauntlet.contribute(game, Sym.MOVE)
	game.ask("Strafing Run · Bewegung", options, choose, hero, "location")


static func _poison_blast(game: GameController, _p: Dictionary, ctx: Dictionary) -> void:
	var choose := func(delay: bool):
		if delay:
			game.villain_delay += 1
			game.log_msg("  Der nächste Schurkenzug wird um eine Heldenkarte verzögert.")
		else:
			_bonus_actions(game, {"tokens":{Sym.ATTACK:2}}, ctx)
	game.ask("Poison Blast", [{"label":"Zwei zusätzliche Angriffe","value":false},{"label":"Schurkenzug verzögern","value":true}], choose, ctx.hero, "option")


static func _squirrel_army(game: GameController, _p: Dictionary, ctx: Dictionary) -> void:
	var hero: HeroState = ctx.hero
	var steps := []
	for loc in game.locations:
		steps.append(_single_damage_at.bind(game, hero, loc.index))
	game._add_steps(steps)


static func _single_damage_at(game: GameController, hero: HeroState, index: int) -> void:
	var targets := _targets(game, index, 1)
	game.ask("Squirrel Army · " + game.locations[index].name, targets, func(kind: String): _hit(game, index, kind, 1), hero, "option")


static func _reveal_top_plan(game: GameController, title: String) -> MasterPlanCard:
	if game.villain.deck.is_empty():
		game.log_msg("  Keine Masterplan-Karte im Deck.")
		return null
	var card: MasterPlanCard = game.villain.deck.cards[0]
	game.log_msg("  %s · %s" % [title, card.describe()])
	game.cue({"kind":"effect","title":title,"location":game.villain.location,"message":card.describe(),"art":card.art,"trigger":"special"})
	return card


static func _night_vision(game: GameController, _p: Dictionary, ctx: Dictionary) -> void:
	var card := _reveal_top_plan(game, "Night Vision")
	if card == null or card.movement == "stone":
		return
	var choose := func(bottom: bool):
		if bottom and not game.villain.deck.is_empty() and game.villain.deck.cards[0] == card:
			game.villain.deck.put_bottom(game.villain.deck.draw())
	game.ask("Night Vision · " + card.describe(), [{"label":"Oben lassen","value":false},{"label":"Unter das Deck legen","value":true}], choose, ctx.hero, "option")


static func _common_sense(game: GameController, _p: Dictionary, ctx: Dictionary) -> void:
	var hero: HeroState = ctx.hero
	var count := 0
	for entry in game.storyline:
		if entry.get("type") == "hero" and entry.get("hero") == hero and not entry.get("facedown", false):
			var card: HeroCard = entry.card
			if card.has_special():
				count += 1
	if game.villain.in_play and count > game.villain.health:
		game._win("Squirrel Girl gewinnt durch Common Sense.")
	else:
		game.log_msg("  Common Sense: %d Spezialkarten, %d Schurken-LP." % [count, game.villain.health])


static func _expert_detective(game: GameController, _p: Dictionary, ctx: Dictionary) -> void:
	var card := _reveal_top_plan(game, "Expert Detective")
	if card != null and card.movement != "stone":
		var hero: HeroState = ctx.hero
		hero.tokens[Sym.WILD] += maxi(0, card.move)


static func _private_investigator(game: GameController, _p: Dictionary, ctx: Dictionary) -> void:
	_reveal_top_plan(game, "Private Investigator")
	var hero: HeroState = ctx.hero
	var options := _destinations(game, hero)
	options.append({"label":"Hier bleiben","value":hero.location})
	game.ask("Private Investigator · Zielort", options, func(i: int): game.move_hero(hero, i), hero, "location")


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


static func _hunter_skills(game: GameController, _p: Dictionary, ctx: Dictionary) -> void:
	var options := [{"label":"Kein Ziel auswählen","value":{}}]
	if game.villain.in_play:
		options.append({"label":game.villain.name,"value":{"kind":"villain"}})
	for loc in game.locations:
		if loc.has_active_threat() and loc.threat.henchman:
			options.append({"label":loc.name + " · " + loc.threat.name,"value":{"kind":"henchman","location":loc.index,"id":loc.threat.id}})
		for slot in loc.tokens.size():
			if loc.tokens[slot] == Sym.THUG:
				options.append({"label":"%s · Handlanger %d" % [loc.name, slot + 1],"value":{"kind":"thug","location":loc.index,"slot":slot}})
	var choose := func(target: Dictionary):
		game.turn["hunter_target"] = target
		game.log_msg("  Hunter Skills · Angriffe gegen das gewählte Einzelziel werden verdoppelt.")
	game.ask("Hunter Skills · Einzelziel auswählen", options, choose, ctx.hero, "option")

static func _cat_instincts(game: GameController, _p: Dictionary, ctx: Dictionary) -> void:
	var hero: HeroState = ctx.hero
	game._add_steps([_cat_token.bind(game, hero), _cat_token.bind(game, hero)])


static func _cat_token(game: GameController, hero: HeroState) -> void:
	var options := []
	for symbol in [Sym.MOVE, Sym.ATTACK, Sym.HEROIC]:
		options.append({"label":Sym.label(symbol), "value":symbol})
	var gain := func(symbol: String):
		hero.tokens[symbol] += 1
	game.ask("Cat Instincts · Marker auswählen", options, gain, hero, "option")


static func _cat_luck(game: GameController, _p: Dictionary, ctx: Dictionary) -> void:
	game.plan_luck_hero = ctx.hero


static func _avatar_of_life(game: GameController, _p: Dictionary, _ctx: Dictionary) -> void:
	game.skip_next_plan = true


static func _immortality(game: GameController, _p: Dictionary, _ctx: Dictionary) -> void:
	game.log_msg("  Immortality schützt die letzte Handkarte, solange die Karte offen ausliegt.")


static func _quantum_magic(game: GameController, _p: Dictionary, ctx: Dictionary) -> void:
	var slots: Array = []
	var cards: Array = []
	for i in game.villain.deck.size():
		var card: MasterPlanCard = game.villain.deck.cards[i]
		if game.gauntlet.marker(card):
			continue
		slots.append(i)
		cards.append(card)
		if slots.size() == 3:
			break
	_quantum_order(game, ctx.hero, slots, cards)


static func _quantum_order(game: GameController, hero: HeroState, slots: Array, cards: Array) -> void:
	if slots.is_empty():
		return
	var options := []
	for i in cards.size():
		var card: MasterPlanCard = cards[i]
		options.append({"label":card.describe(), "value":i, "art":card.art})
	var choose := func(i: int):
		var slot: int = slots.pop_front()
		var card: MasterPlanCard = cards.pop_at(i)
		game.villain.deck.cards[slot] = card
		_quantum_order(game, hero, slots, cards)
	game.ask("Quantum Magic · Nächste Karte festlegen", options, choose, hero, "option")


static func _dora_milaje(game: GameController, _p: Dictionary, ctx: Dictionary) -> void:
	var hero: HeroState = ctx.hero
	hero.bodyguard = true
	game.log_msg("  Dora Milaje ist bis zum nächsten Zug aktiv.")


static func _spymaster(game: GameController, _p: Dictionary, ctx: Dictionary) -> void:
	game.next_spawn_guard = ctx.hero
	game.log_msg("  Spymaster schützt den Ort beim nächsten Masterplan.")


static func _peek_own_deck(game: GameController, _p: Dictionary, ctx: Dictionary) -> void:
	var hero: HeroState = ctx.hero
	if hero.deck.cards.is_empty():
		return
	var card: HeroCard = hero.deck.cards[0]
	var choose := func(bottom: bool):
		if bottom and not hero.deck.cards.is_empty() and hero.deck.cards[0] == card:
			hero.deck.put_bottom(hero.deck.draw())
	game.ask("Accomplished Strategist · " + card.name, [{"label":"Oben lassen","value":false,"art":card.art},{"label":"Unter das Deck legen","value":true,"art":card.art}], choose, hero, "option")

static func _psionic_field(game: GameController, _p: Dictionary, _ctx: Dictionary) -> void:
	game.next_psionic_field = true


static func _chaos_magic(game: GameController, _p: Dictionary, ctx: Dictionary) -> void:
	var hero: HeroState = ctx.hero
	var options := []
	for other in game.heroes:
		if other == hero or other.ko or other.eliminated or other.hand.is_empty():
			continue
		if game.storyline.any(func(entry): return entry.get("hero") == other and not entry.get("facedown", false)):
			options.append({"label":other.name,"value":other})
	options.append({"label":"Kein Tausch","value":null})
	var choose_hero := func(other):
		if other != null:
			_swap_hand_story(game, other, "Chaos Magic", false)
	game.ask("Chaos Magic · Anderen Helden wählen", options, choose_hero, hero, "hero")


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
static func _shuffle_plans(game: GameController) -> void:
	var slots: Array = []
	var cards: Array = []
	for i in game.villain.deck.size():
		if not game.gauntlet.marker(game.villain.deck.cards[i]):
			slots.append(i)
			cards.append(game.villain.deck.cards[i])
	var shuffled := Deck.new(cards)
	shuffled.shuffle(game.rng)
	for i in slots.size():
		game.villain.deck.cards[slots[i]] = shuffled.cards[i]


static func _book_vishanti(game: GameController, _p: Dictionary, ctx: Dictionary) -> void:
	var options := [{"label":"Nicht entfernen","value":-1}]
	for i in game.villain.deck.size():
		var card: MasterPlanCard = game.villain.deck.cards[i]
		if not game.gauntlet.marker(card):
			options.append({"label":card.describe(),"value":i,"art":card.art})
	var choose := func(index: int):
		if index < 0:
			return
		# Retain fixed marker slots by shifting real plans through real slots.
		var card: MasterPlanCard = game.villain.deck.cards[index]
		var last := index
		for i in range(index+1, game.villain.deck.size()):
			if not game.gauntlet.marker(game.villain.deck.cards[i]):
				game.villain.deck.cards[last] = game.villain.deck.cards[i]
				last = i
		game.villain.deck.cards.remove_at(last)
		_shuffle_plans(game)
		game.log_msg("  Book of Vishanti entfernt " + card.name + ".")
	game.ask("Book of Vishanti · Masterplan entfernen", options, choose, ctx.hero, "option")


static func _cloak_levitation(game: GameController, _p: Dictionary, ctx: Dictionary) -> void:
	var hero: HeroState = ctx.hero
	var options := [{"label":"Eine Bewegung","value":false}]
	for i in game.neighbors(hero.location):
		if not _targets(game, i, 1).is_empty() or game.gauntlet.can_spend_special(game, hero, Sym.ATTACK):
			options.append({"label":"Ein Angriff am Nachbarort","value":true})
			break
	var choose := func(attack: bool):
		if attack:
			_remote_attack(game, {"amount":1,"title":"Cloak of Levitation"}, ctx)
		else:
			_one_move(game, hero)
	game.ask("Cloak of Levitation", options, choose, hero, "option")


static func _eye_agamotto(game: GameController, _p: Dictionary, ctx: Dictionary) -> void:
	var options := [{"label":"Keine Karte zurücklegen","value":-1}]
	for i in game.storyline.size():
		var entry: Dictionary = game.storyline[i]
		if entry.get("type") == "villain" and not game.gauntlet.marker(entry.card):
			var card: MasterPlanCard = entry.card
			options.append({"label":"#%d · %s" % [i+1,"Verdeckter Masterplan" if entry.get("facedown",false) else card.name],"value":i})
	var choose := func(index: int):
		if index < 0:
			return
		var entry: Dictionary = game.storyline.pop_at(index)
		game.villain.deck.put_bottom(entry.card)
		_shuffle_plans(game)
	game.ask("Eye of Agamotto · Masterplan aus der Storyline wählen", options, choose, ctx.hero, "storyline")


static func _orb_agamotto(game: GameController, _p: Dictionary, _ctx: Dictionary) -> void:
	game.log_msg("  Orb of Agamotto deckt den obersten Masterplan auf, solange diese Karte offen ausliegt.")

static func _electroshock_batons(game: GameController, _p: Dictionary, ctx: Dictionary) -> void:
	var hero: HeroState = ctx.hero
	var steps := []
	for i in game.neighbors(hero.location):
		steps.append(_attack.bind(game, hero, i, 1))
	game._add_steps(steps)


static func _image_projection(game: GameController, _p: Dictionary, _ctx: Dictionary) -> void:
	var steps := []
	for hero in game.heroes:
		steps.append(_swap_hand_story.bind(game, hero, "Image Projection", true))
	steps.append(_remove_top_real_plan.bind(game))
	game._add_steps(steps)


static func _remove_top_real_plan(game: GameController) -> void:
	for i in game.villain.deck.size():
		var card: MasterPlanCard = game.villain.deck.cards[i]
		if not game.gauntlet.marker(card):
			# Do not reveal a previously hidden card when it is removed.
			game.villain.deck.cards.remove_at(i)
			game.log_msg("  Image Projection · Ein Masterplan wird aus dem Spiel entfernt.")
			return

static func _astral_projection(game: GameController, _p: Dictionary, _ctx: Dictionary) -> void:
	game.turn["astral_projection"] = true


static func _empathic_manipulation(game: GameController, _p: Dictionary, _ctx: Dictionary) -> void:
	game.next_bam_cancel = true


static func _elongation(game: GameController, _p: Dictionary, _ctx: Dictionary) -> void:
	game.turn["elongation"] = true


static func _appearance_alteration(game: GameController, _p: Dictionary, _ctx: Dictionary) -> void:
	for symbol in Sym.ACTIONS:
		game.turn.pool[Sym.WILD] += int(game.turn.pool.get(symbol, 0))
		game.turn.pool[symbol] = 0


static func _morphogenetics(game: GameController, _p: Dictionary, ctx: Dictionary) -> void:
	_morph_swap(game, ctx.hero, [], [])


static func _morph_swap(game: GameController, hero: HeroState, used_story: Array, used_hand: Array) -> void:
	var stories := [{"label":"Fertig","value":-1}]
	for i in game.storyline.size():
		var entry: Dictionary = game.storyline[i]
		if i not in used_story and entry.get("hero") == hero and not entry.get("facedown", false):
			stories.append({"label":"#%d · %s" % [i+1,entry.card.name],"value":i})
	var hands := [{"label":"Fertig","value":-1}]
	for i in hero.hand.size():
		if i not in used_hand:
			hands.append({"label":hero.hand[i].name + " · " + Sym.list_text(hero.hand[i].symbols),"value":i,"card_index":i})
	if stories.size() <= 1 or hands.size() <= 1:
		return
	var choose_story := func(story_index: int):
		if story_index < 0:
			return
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
			for symbol in Sym.ALL:
				game.turn.pool[symbol] = maxi(0, int(game.turn.pool.get(symbol, 0)) + after.count(symbol) - before.count(symbol))
			used_story.append(story_index)
			used_hand.append(hand_index)
			_morph_swap(game, hero, used_story, used_hand)
		game.ask("Morphogenetics · Handkarte wählen", hands, choose_hand, hero, "option")
	game.ask("Morphogenetics · Storyline-Karte wählen", stories, choose_story, hero, "option")

static func _master_marksman(game: GameController, _p: Dictionary, _ctx: Dictionary) -> void:
	var sources := {}
	var symbols: Array = _shared_symbols(game)
	for symbol in Sym.ALL:
		sources[symbol] = mini(symbols.count(symbol), int(game.turn.pool.get(symbol, 0)))
	game.turn["marksman_sources"] = sources


static func _longshot(game: GameController, _p: Dictionary, ctx: Dictionary) -> void:
	var hero: HeroState = ctx.hero
	var opposite := posmod(hero.location + int(game.locations.size() / 2.0), game.locations.size())
	_attack(game, hero, opposite, 2)


static func _martial_artist(game: GameController, _p: Dictionary, ctx: Dictionary) -> void:
	var hero: HeroState = ctx.hero
	hero.martial_artist = true


static func _special_ops_training(game: GameController, _p: Dictionary, ctx: Dictionary) -> void:
	var hero: HeroState = ctx.hero
	var options := _destinations(game, hero)
	options.append({"label":"Hier bleiben","value":hero.location})
	var choose := func(index: int):
		if index != hero.location:
			game.move_hero(hero,index)
		game._add_steps([_attack.bind(game,hero,index,2)])
	game.ask("Special Ops Training · Zielort", options, choose, hero, "location")


static func _heavy_firepower(game: GameController, _p: Dictionary, ctx: Dictionary) -> void:
	var hero: HeroState = ctx.hero
	var options := []
	for loc in game.locations:
		options.append({"label":loc.name,"value":loc.index})
	var choose := func(index: int):
		var nearby: Array = game.neighbors(index)
		game._add_steps([_attack.bind(game,hero,index,2),_attack.bind(game,hero,nearby[0],1),_attack.bind(game,hero,nearby[1],1)])
	game.ask("Heavy Firepower · Zielort wählen", options, choose, hero, "location")


static func _precision_shot(game: GameController, _p: Dictionary, ctx: Dictionary) -> void:
	game.turn["precision_shot"] = true
	var hero: HeroState = ctx.hero
	_attack(game, hero, hero.location, 4, true)

static func _director_of_shield(game: GameController, p: Dictionary, ctx: Dictionary) -> void:
	var symbol := str(p.get("symbol", Sym.MOVE))
	var options := []
	for hero in game.heroes:
		if not hero.ko and not hero.eliminated:
			options.append({"label":hero.name,"value":hero})
	var choose := func(hero: HeroState):
		match symbol:
			Sym.MOVE:
				var targets := [{"label":"Nicht bewegen","value":hero.location}]
				var reachable := {}
				for direction in [-1,1]:
					var index := hero.location
					var cost := 0
					for step in range(2):
						cost += 2 if game.locations[index].has_passive("entangling_trap") else 1
						if cost > 2:
							break
						index = posmod(index+direction, game.locations.size())
						reachable[index] = true
				for index in reachable:
					targets.append({"label":game.locations[index].name,"value":index})
				var move := func(index: int):
					if index != hero.location:
						game.move_hero(hero,index)
				game.ask("Director of S.H.I.E.L.D. · Zielort", targets, move, hero, "location")
			Sym.HEROIC:
				_heroic_at(game,hero,hero.location,2)
			Sym.ATTACK:
				_attack(game,hero,hero.location,2)
	game.ask("Director of S.H.I.E.L.D. · Held wählen", options, choose, ctx.hero, "hero")


static func _neutron_targets(game: GameController, hero: HeroState) -> Array:
	var loc: LocationState = game.locations[hero.location]
	var options := []
	if game.villain.location == hero.location and game.can_damage_villain() and game.villain.health > 1:
		options.append({"label":game.villain.name,"value":"villain"})
	if game.can_hit_henchman(loc) and loc.threat.remaining_health() > 1:
		options.append({"label":loc.threat.name,"value":"henchman"})
	return options


static func _neutron_disintegrator(game: GameController, _p: Dictionary, ctx: Dictionary) -> void:
	var hero: HeroState = ctx.hero
	var loc: LocationState = game.locations[hero.location]
	var choose := func(kind: String):
		game.turn["no_attack_actions"] = true
		if kind == "villain":
			var damage: int = game.villain.health - 1
			game.damage_villain(damage)
			# Armor may prevent a point; the printed effect continues to one health.
			if game.villain.health > 1 and game.can_damage_villain():
				game.damage_villain(game.villain.health - 1)
		else:
			_hit(game,hero.location,kind,loc.threat.remaining_health()-1)
	game.ask("Neutron Disintegrator · Gegner wählen", _neutron_targets(game,hero), choose, hero, "option")


static func _nice_duck(game: GameController, _p: Dictionary, ctx: Dictionary) -> void:
	var hero: HeroState = ctx.hero
	var loc: LocationState = game.locations[hero.location]
	var steps := []
	if game._person_cost(loc,Sym.THUG) <= 2:
		for i in loc.count(Sym.THUG):
			steps.append(_hit.bind(game,hero.location,"thug",2))
	if game.can_hit_henchman(loc):
		steps.append(_hit.bind(game,hero.location,"henchman",2))
	if game.villain.location == hero.location and game.can_damage_villain():
		steps.append(_hit.bind(game,hero.location,"villain",2))
	game._add_steps(steps)

static func _khonshu_power(game: GameController, _p: Dictionary, ctx: Dictionary) -> void:
	var hero: HeroState = ctx.hero
	var count := 0
	for entry in game.storyline:
		if entry.get("hero") == hero and not entry.get("facedown", false) and entry.card.has_special():
			count += 1
	_bonus_actions(game,{"tokens":{Sym.WILD:count}},ctx)


static func _moon_knight_suit(game: GameController, _p: Dictionary, ctx: Dictionary) -> void:
	var hero: HeroState = ctx.hero
	hero.moon_knight_suit = true


static func _reshuffle_hand(game: GameController, _p: Dictionary, ctx: Dictionary) -> void:
	var hero: HeroState = ctx.hero
	hero.deck.cards.append_array(hero.hand)
	hero.hand.clear()
	hero.deck.shuffle(game.rng)
	hero.draw_cards(3)


static func _lyla_assistance(game: GameController, _p: Dictionary, ctx: Dictionary) -> void:
	var hero: HeroState = ctx.hero
	var options := []
	for loc in game.locations:
		if not _heroic_targets(game,hero,loc,1).is_empty():
			options.append({"label":loc.name,"value":loc.index})
	var choose := func(index: int):
		_heroic_at(game,hero,index,1)
	game.ask("LYLA Assistance · Zielort wählen",options,choose,hero,"location")


static func _enhanced_senses(game: GameController, _p: Dictionary, ctx: Dictionary) -> void:
	var hero: HeroState = ctx.hero
	hero.invulnerable = true


static func _claws_2099(game: GameController, _p: Dictionary, ctx: Dictionary) -> void:
	game.turn["precision_shot"] = true
	var hero: HeroState = ctx.hero
	_attack(game,hero,hero.location,2,true)
