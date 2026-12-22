extends VillainBehaviour
## Days of Future Past. Store the deck off-table, including through saves.
var reserved: Deck
var jump_pending := false
var escape_health := 4
var yellow := 5
var red := 10


func setup(g: GameController, _threats: Array, _start: int) -> void:
	var v := g.villain
	var def: Dictionary = g.db.villains[v.id]
	reserved = v.deck
	v.deck = Deck.new()
	v.in_play = false
	g.villain_damageable = false
	escape_health = int(def.escape_health)
	yellow = int(def.plot.yellow)
	red = int(def.plot.red)
	g.sentinels = SentinelProtocol.new()
	g.sentinels.setup(g, def.sentinel_health[str(g.heroes.size())])


func has_hud_counter() -> bool:
	return true


func hud_counter(g: GameController) -> String:
	return "AKTIVIERUNG  %d / %d" % [g.villain.plot_value, g.villain.plot_max]


func after_hero_turn(g: GameController, _hero: HeroState) -> void:
	if g.villain.in_play:
		_jump(g)
	elif g.sentinels.living().is_empty():
		enter(g)


func enter(g: GameController) -> void:
	var v := g.villain
	v.in_play = true
	v.location = g.sentinels.origin
	v.deck = reserved
	reserved = null
	v.ko_text = "Ein K.O. scheidet den Helden aus. Bei Verlust des letzten Helden endet die Partie."
	g.villain_damageable = true
	g.villain_interval = 2
	g.villain_delay = 0
	g.hero_cards_since_villain = 0
	g.log_msg("[b]Nimrod erscheint in %s und ist sofort verwundbar![/b]" % g.locations[v.location].name)
	g.cue({"kind":"notice","title":"NIMROD","message":"Unter Druck  ·  Ein Masterplan nach je 2 Heldenkarten"})


func on_knock_out(g: GameController, hero: HeroState) -> bool:
	if not g.villain.in_play:
		var analyzers := g.locations.filter(func(l): return l.has_passive("data_analyzer")).size()
		g.advance_plot(1 + analyzers)
	else:
		hero.eliminated = true
		g.log_msg("  %s scheidet aus." % hero.name)
		if g.heroes.all(func(h): return h.eliminated):
			g._lose("Nimrod hat alle Helden ausgeschaltet.")
	return true


func on_clear(g: GameController) -> void:
	var v := g.villain
	if v.plot_value > 0:
		v.plot_value -= 1
		g.log_msg("  Aktivierung sinkt auf %d." % v.plot_value)
		g.cue({"kind":"plot","from":v.plot_value + 1,"to":v.plot_value})


func on_villain_damaged(g: GameController, _amount: int) -> void:
	if g.villain.health <= escape_health:
		jump_pending = true


func on_villain_turn_end(g: GameController) -> void:
	_jump(g)


func _jump(g: GameController) -> void:
	if jump_pending:
		jump_pending = false
		var distance := g.locations.size() / 2
		g._add_steps([g._arrive.bind(posmod(g.villain.location + distance, g.locations.size()), distance, 1,
			"Nimrod weicht zum gegenüberliegenden Ort aus.")])


func movement_target(g: GameController, _card: MasterPlanCard) -> int:
	var largest := -1
	for h: HeroState in g.heroes:
		if not h.ko and not h.eliminated:
			largest = maxi(largest, h.hand.size())
	for step in range(1, g.locations.size() + 1):
		var index := posmod(g.villain.location + step, g.locations.size())
		for h: HeroState in g.VillainRules.present(g, index):
			if h.hand.size() == largest:
				return index
	return -1


func bam_damage(value: int) -> int:
	return 3 if value >= red else 2 if value >= yellow else 1


func bam_targets(g: GameController) -> Array:
	return g.VillainRules.present(g, g.villain.location)


func effect(g: GameController, key: String, _ctx: Dictionary) -> void:
	var v := g.villain
	match key:
		"bam":
			var amount := bam_damage(v.plot_value)
			g.queue_effects([{"op":"damage_heroes", "where":"here", "amount":amount}], {"location":v.location})
		"then_bam":
			if not g.plan_bam_cancel:
				g.trigger_bam(true)
		"recover":
			var count := g.heroes.filter(func(h): return not h.eliminated).size()
			v.health = mini(v.max_health, v.health + count)
			g.log_msg("  Nimrod hat wieder %d/%d Leben." % [v.health, v.max_health])
