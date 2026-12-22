extends VillainBehaviour
## Scarlet Witch & Quicksilver (X-Men First Class). The villain pawn is Quicksilver: he
## follows the printed movement and the placements gather around him. Scarlet Witch is
## a companion figure with her own health and her own number on each master plan
## ("companion_move"). A defeated sibling stays in play and keeps acting; the heroes
## win only while both are at 0 health. Reality Warping restores both.

const Kit := preload("res://scripts/core/expansion_villain_effects.gd")

var witch: VillainCompanion
## Where both start (and return with Reality Warping), and where the heroes started.
var start := 0
var hero_start := 0
## Master plan id -> Scarlet Witch's distance on that card.
var witch_moves := {}
## Locations Quicksilver left, entered or moved through during the current plan.
var path: Array = []
## Superhuman Speed: Quicksilver takes no damage until the next villain turn.
var speeding := false


func setup(g: GameController, _threats: Array, p_start: int) -> void:
	var data: Dictionary = g.db.villains[g.villain.id]
	var c: Dictionary = data.get("companion", {})
	var hp: Dictionary = c.get("health", {})
	var health := int(hp.get(str(g.heroes.size()), hp.get("default", 3)))
	witch = VillainCompanion.make(str(c.get("id", "")), str(c.get("name", "")), Color(str(c.get("color", "#ffffff"))),
		str(c.get("art", "")), g.villain.location, health)
	start = g.villain.location
	hero_start = p_start
	for entry: Dictionary in data.get("master_plan", []):
		witch_moves[str(entry.get("id", ""))] = int(entry.get("companion_move", 0))
	g.log_msg("  %s (%d Leben) beginnt mit %s in %s." % [witch.name, witch.health, g.villain.name, g.locations[start].name])


func companions(_g: GameController) -> Array:
	return [witch] if witch != null else []


func has_hud_counter() -> bool:
	return true


func hud_counter(_g: GameController) -> String:
	if witch == null:
		return ""
	# The HUD line is narrow: "S. WITCH 3/3".
	var words := witch.name.to_upper().split(" ")
	var label := witch.name.to_upper() if words.size() < 2 else "%s. %s" % [words[0].left(1), " ".join(words.slice(1))]
	return "%s %d/%d" % [label, witch.health, witch.max_health]


func on_villain_turn(_g: GameController) -> void:
	speeding = false


func start_plan() -> void:
	path.clear()


func on_villain_turn_end(_g: GameController) -> void:
	if witch != null:
		witch.held = false


## Quicksilver's movement (or his stop) also moves Scarlet Witch by her number.
func on_villain_moved(g: GameController, origin: int, distance: int, direction: int) -> void:
	var n := g.locations.size()
	if distance > 0:
		for step in distance + 1:
			path.append(posmod(origin + step * direction, n))
	var card := _current_plan(g)
	var steps := int(witch_moves.get(card.id if card != null else "", 0))
	if witch.held:
		witch.held = false
		g.log_msg("  %s ist vereist und bleibt in %s." % [witch.name, g.locations[witch.location].name])
		return
	if steps <= 0:
		return
	witch.location = posmod(witch.location + steps, n)
	var message := "Zieht %d Ort(e) im Uhrzeigersinn nach %s." % [steps, g.locations[witch.location].name]
	g.log_msg("  %s · %s" % [witch.name, message])
	g.cue({"kind":"notice", "title":witch.name, "location":witch.location, "message":message})


func _current_plan(g: GameController) -> MasterPlanCard:
	for i in range(g.storyline.size() - 1, -1, -1):
		var entry: Dictionary = g.storyline[i]
		if entry.type == "villain" and not entry.get("facedown", false):
			return entry.card
	return null


func bam_targets(g: GameController) -> Array:
	return _heroes_in(g, [witch.location] + g.neighbors(witch.location) + path)


func effect(g: GameController, key: String, ctx: Dictionary) -> void:
	match key:
		"bam":
			var around: Array = [witch.location] + g.neighbors(witch.location)
			Kit.damage(g, _heroes_in(g, around), 1)
			Kit.damage(g, _heroes_in(g, path), 1)
		"superhuman_speed":
			speeding = true
			g.log_msg("  %s kann bis zum nächsten Schurkenzug keinen Schaden erleiden." % g.villain.name)
		"reality_warping":
			_reality_warping(g)
		"chaos_magic":
			var loc: LocationState = g.locations[int(ctx.get("location", -1))]
			if loc.has_active_threat() and loc.threat.needs(Sym.HEROIC):
				g.log_msg("  %s · 1 Heldentat-Marker aus dem Vorrat (%s)." % [loc.threat.name, loc.threat.progress_text()])
				if g.contribute_threat(loc, Sym.HEROIC):
					g._threat_cleared(loc)


func _heroes_in(g: GameController, indices: Array) -> Array:
	return g.heroes.filter(func(h: HeroState) -> bool: return not h.ko and not h.eliminated and h.location in indices)


## Facedown plans go back into the deck; both siblings return healed; the heroes go
## back to their start and refill their hands from the start of the storyline.
func _reality_warping(g: GameController) -> void:
	var back := 0
	for entry: Dictionary in g.storyline.duplicate():
		if entry.type == "villain" and entry.get("facedown", false):
			g.storyline.erase(entry)
			g.villain.deck.cards.append(entry.card)
			back += 1
	if back > 0:
		g.villain.deck.shuffle(g.rng)
		g.log_msg("  %d verdeckte Masterpläne werden ins Deck gemischt." % back)
	g.villain.health = g.villain.max_health
	witch.health = witch.max_health
	witch.location = start
	g._arrive(start, 0, 1, "Reality Warping · zurück an den Startort, volles Leben.")
	for h: HeroState in g.heroes:
		if not h.eliminated and h.location != hero_start:
			g.move_hero(h, hero_start, " (Reality Warping)")
	for h: HeroState in g.heroes:
		var taken := 0
		while not h.eliminated and h.hand.size() < 3:
			var entry := _earliest_card(g, h)
			if entry.is_empty():
				break
			g.storyline.erase(entry)
			h.hand.append(entry.card)
			taken += 1
		if taken > 0:
			g.log_msg("  %s nimmt %d Karte(n) aus der Storyline auf die Hand." % [h.name, taken])


func _earliest_card(g: GameController, h: HeroState) -> Dictionary:
	for entry: Dictionary in g.storyline:
		if entry.type == "hero" and entry.get("hero") == h:
			return entry
	return {}


func blocks_damage(g: GameController) -> bool:
	return speeding or g.villain.health <= 0


func on_villain_damaged(g: GameController, _amount: int) -> void:
	if g.villain.health <= 0 and not defeat_wins(g):
		_down(g, g.villain.name)


func defeat_wins(_g: GameController) -> bool:
	return witch == null or witch.health <= 0


func companion_damageable(g: GameController, c: VillainCompanion) -> bool:
	return c.health > 1 or not g.has_threat_rule("no_win")


func damage_companion(g: GameController, c: VillainCompanion, amount: int) -> void:
	if amount <= 0 or g.game_over or not g.can_damage_companion(c):
		return
	if g.has_threat_rule("no_win"):
		amount = mini(amount, c.health - 1)
	g.cue({"kind":"damage", "actor":c, "amount":amount})
	c.health = maxi(0, c.health - amount)
	g.log_msg("  %s erleidet %d Schaden (%d/%d)." % [c.name, amount, c.health, c.max_health])
	if c.health > 0:
		return
	if g.villain.health <= 0:
		g._win("Scarlet Witch und Quicksilver wurden besiegt!")
	else:
		_down(g, c.name)


func _down(g: GameController, who: String) -> void:
	var message := "%s ist besiegt, bleibt aber im Spiel. Besiegt jetzt auch den anderen!" % who
	g.log_msg("  " + message)
	g.cue({"kind":"notice", "title":who, "message":message})


func on_knock_out(g: GameController, _hero: HeroState) -> bool:
	g._add_steps([g.blind_plan])
	return true


## Troubled Loyalty: clearing it delays the next villain turn by one card.
func on_threat_cleared(g: GameController, threat: ThreatCard) -> void:
	if threat.id.begins_with("troubled_loyalty"):
		g.villain_delay += 1
		g.log_msg("  %s · Der nächste Schurkenzug wird um 1 Karte verzögert." % threat.name)
