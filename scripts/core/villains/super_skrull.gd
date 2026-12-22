extends VillainBehaviour
## Super-Skrull mirrors the printed actions in order. Movement can put him
## somewhere else before a subsequent symbol is resolved.
const Kit := preload("res://scripts/core/expansion_villain_effects.gd")
const Rules := preload("res://scripts/core/villain_rules.gd")
var matching := false
var double_bam := false


static func register_into(library: EffectLibrary) -> void:
	library.register_action("dashboard_crisis", _offers, _remove, "Krise vom Tableau nehmen")


func start_plan() -> void:
	double_bam = matching
	matching = false


func movement_target(g: GameController, _card: MasterPlanCard) -> int:
	var distance := Rules.next_location(g, g.villain.location, func(loc: LocationState) -> bool:
		return Rules.present(g, loc.index).any(func(h: HeroState) -> bool: return h.ko_tokens == 0))
	return posmod(g.villain.location + distance, g.locations.size())


func blocks_damage(g: GameController) -> bool:
	return g.crisis_tokens.has(g.villain)


func dashboard_counter(g: GameController) -> Dictionary:
	return {"token":"res://assets/textures/tokens/crisis.svg", "count":g.crisis_tokens.get(g.villain, 0)}


func has_hud_counter() -> bool:
	return true


func hud_counter(g: GameController) -> String:
	return "KRISEN  %d    K.O.  %d/%d" % [g.crisis_tokens.get(g.villain, 0), g.villain.ko_count, g.heroes.size()]


static func _offers(g: GameController) -> Array:
	if g.villain.crisis_action == "dashboard" and g.active_hero().location == g.villain.location \
			and g.crisis_tokens.has(g.villain) and g._pool_has(Sym.HEROIC):
		return [{"kind":"dashboard_crisis", "symbol":Sym.HEROIC, "label":"1 Krise von Super-Skrulls Dashboard entfernen"}]
	return []


static func _remove(g: GameController, action: Dictionary) -> void:
	if not _offers(g).is_empty():
		HeroActions._pay(g, Sym.HEROIC, action.get("use_wild", false))
		g.remove_crisis(g.villain)
		g.log_msg("  1 Krise vom Dashboard entfernt.")


func on_knock_out(g: GameController, h: HeroState) -> bool:
	if h.ko_tokens == 0:
		h.ko_tokens = 1
		g.villain.ko_count += 1
		g.log_msg("  %s erhält einen K.O.-Marker." % h.name)
	g._add_steps([g.blind_plan, check_plot.bind(g)])
	return true


func check_plot(g: GameController) -> void:
	if not g.game_over and g.heroes.all(func(h: HeroState) -> bool: return h.ko_tokens > 0):
		g._lose("Alle Helden haben einen K.O.-Marker.")


func person_cost(g: GameController, loc: LocationState, token: String, cost: int) -> int:
	var prefix := "skrull_deception" if token == Sym.CIVILIAN else "skrull_warriors"
	for i: int in [loc.index] + g.neighbors(loc.index):
		var other: LocationState = g.locations[i]
		if other.has_active_threat() and other.threat.id.begins_with(prefix):
			return maxi(cost, 2)
	return cost


func bam_targets(g: GameController) -> Array:
	return Rules.present(g, g.villain.location)


func effect(g: GameController, key: String, ctx: Dictionary) -> void:
	match key:
		"matching":
			matching = true
		"bam":
			Kit.damage(g, bam_targets(g), 1)
			var count := 2 if double_bam and ctx.get("printed", false) else 1
			var entries := []
			for i in range(g.storyline.size() - 1, -1, -1):
				var entry: Dictionary = g.storyline[i]
				if entry.type == "hero":
					entries.push_front(entry)
					if entries.size() >= count:
						break
			for entry: Dictionary in entries:
				if entry.get("facedown", false):
					continue
				for s: String in GameController.story_symbols(entry):
					g._add_steps([_copy.bind(g, s)])
				if entry.card.has_special():
					g._add_steps([_copy.bind(g, "special")])
		"decoys":
			if not g.locations[ctx.location].tokens.is_empty():
				g.add_crisis(g.villain)
		"spies", "attack":
			var token := Sym.CIVILIAN if key == "spies" else Sym.THUG
			for loc: LocationState in g.locations:
				if loc.count(token) > 0:
					g._add_steps([_hit.bind(g, loc.index)])


func _hit(g: GameController, index: int) -> void:
	Kit.choose(g, Rules.present(g, index), 1)


func _copy(g: GameController, symbol: String) -> void:
	var i := g.villain.location
	match symbol:
		Sym.ATTACK:
			_hit(g, i)
		Sym.HEROIC:
			for neighbor: int in g.neighbors(i):
				g._add_steps([_hit.bind(g, neighbor)])
		Sym.MOVE:
			g._arrive((i + 1) % g.locations.size(), 1, 1, "Super-Skrull kopiert eine Bewegung.")
		Sym.WILD:
			g.add_crisis(g.villain)
		"special":
			g.villain.health += 1
			g.log_msg("  Super-Skrull erhält 1 Leben (%d)." % g.villain.health)
