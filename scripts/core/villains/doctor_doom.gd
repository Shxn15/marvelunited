extends VillainBehaviour
## A Doombot occupies one thug space. Pieces on unfinished missions or Takeover
## are out of the supply, just like those on the six locations.
const Kit := preload("res://scripts/core/expansion_villain_effects.gd")
const Rules := preload("res://scripts/core/villain_rules.gd")
var supply := 0


static func register_into(library: EffectLibrary) -> void:
	library.register_action("forfeit_crisis", _offers, _forfeit, "Eigene Krise ablegen")


func setup(g: GameController, _threats: Array, _start: int) -> void:
	var definition: Dictionary = g.db.villains[g.villain.id]
	supply = int(definition.doombot_supply)
	var home := g.villain_start
	home.threat = null
	for slot in home.tokens.size():
		if home.tokens[slot] == Sym.THUG:
			home.tokens[slot] = placement_piece(g, Sym.DOOMBOT)


func movement_target(g: GameController, _card: MasterPlanCard) -> int:
	return g.villain_start.index


func blocks_damage(g: GameController) -> bool:
	return g.locations[g.villain.location].count(Sym.DOOMBOT) > 0


func available(g: GameController) -> int:
	var left := supply - g.challenges.excess.count(Sym.DOOMBOT)
	for loc: LocationState in g.locations:
		left -= loc.count(Sym.DOOMBOT)
	for m: Dictionary in g.missions:
		if not m.complete:
			left -= m.get("bots", []).size()
	return maxi(0, left)


func placement_piece(g: GameController, token: String) -> String:
	return Sym.THUG if token == Sym.DOOMBOT and available(g) == 0 else token


func has_hud_counter() -> bool:
	return true


func hud_counter(g: GameController) -> String:
	return "DOOMBOTS  %d/%d" % [available(g), supply]


func _near(g: GameController, index: int, prefix: String) -> int:
	var count := 0
	for i: int in [index] + g.neighbors(index):
		var loc: LocationState = g.locations[i]
		if loc.has_active_threat() and loc.threat.id.begins_with(prefix):
			count += 1
	return count


func extra_placements(g: GameController, index: int, token: String) -> int:
	return _near(g, index, "auto_assembly") if token == Sym.DOOMBOT else 0


func person_cost(g: GameController, loc: LocationState, token: String, cost: int) -> int:
	# A generic damage effect targets an ordinary thug first if both are present.
	if token == Sym.DOOMBOT or (token == Sym.THUG and Sym.THUG not in loc.tokens and Sym.DOOMBOT in loc.tokens):
		if _near(g, loc.index, "additional_armor") > 0:
			return 2
	return cost


func on_thug_defeated(g: GameController, index: int, piece := Sym.THUG) -> void:
	if piece == Sym.DOOMBOT:
		for n in _near(g, index, "self_destruct"):
			Kit.damage(g, Rules.present(g, index), 1)


static func _offers(g: GameController) -> Array:
	if g.villain.crisis_action != "hero" or g.turn.get("crisis_paid", false) or not g.crisis_tokens.has(g.active_hero()):
		return []
	var offers := []
	for s: String in Sym.ALL:
		if g.remaining(s) > 0 and not HeroActions.barred(g, s):
			offers.append({"kind":"forfeit_crisis", "symbol":s, "label":"1 Aktion für eine eigene Krise opfern"})
	return offers


static func _forfeit(g: GameController, action: Dictionary) -> void:
	for offer: Dictionary in _offers(g):
		if action.get("symbol") == offer.symbol:
			g.ActionRules.pay(g.turn, g.active_hero().tokens, offer.symbol, action.get("use_wild", false), true)
			g.turn.crisis_paid = true
			g.remove_crisis(g.active_hero())
			g.log_msg("  %s opfert eine Aktion und legt eine Krise ab." % g.active_hero().name)
			return


func bam_targets(g: GameController) -> Array:
	var targets := []
	for loc: LocationState in g.locations:
		if loc.index == g.villain.location or loc.count(Sym.DOOMBOT) > 0:
			targets.append_array(Rules.present(g, loc.index))
	return targets


func effect(g: GameController, key: String, _ctx: Dictionary) -> void:
	match key:
		"bam":
			for h: HeroState in bam_targets(g):
				var extra := int(g.locations[h.location].count(Sym.DOOMBOT) > 0)
				g._add_steps([g.damage_hero.bind(h, int(h.location == g.villain.location) + extra)])
			g._add_steps([g.advance_plot.bind(2)])
		"trap", "crisis":
			var count := 0
			var heroes := []
			for h: HeroState in g.heroes:
				count += int(g.crisis_tokens.get(h, 0))
				if not h.ko and not h.eliminated and not g.protected_from_plan(h):
					heroes.append(h)
			if key == "trap":
				g.advance_plot(count)
			if not g.game_over:
				g._add_steps([Kit.choose.bind(g, heroes, 1, true)])
		"robots":
			var loc: LocationState = g.locations[g.villain.location]
			for i in loc.tokens.size():
				if loc.tokens[i] == Sym.CIVILIAN:
					loc.tokens[i] = placement_piece(g, Sym.DOOMBOT)
		"tokens", "card":
			for h: HeroState in g.heroes:
				g._add_steps([_demand.bind(g, h, key)])


func _demand(g: GameController, h: HeroState, key: String) -> void:
	if h.ko or h.eliminated or g.protected_from_plan(h):
		return
	var options := [{"label":"1 Krise nehmen", "value":-1}]
	if key == "tokens" and h.total_tokens() > 0:
		options.append({"label":"Alle Aktionsmarker ablegen", "value":-2})
	elif key == "card":
		options.append_array(Kit.hand_options(h))
	var choose := func(choice: int) -> void:
		if choice == -1:
			g.add_crisis(h)
		elif choice == -2:
			for s: String in Sym.ALL:
				h.tokens[s] = 0
		else:
			g._discard_card(choice, h)
	g.ask("Doctor Doom · %s wählt" % h.name, options, choose, h, "option")
