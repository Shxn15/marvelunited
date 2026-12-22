extends VillainBehaviour
## Stryfe (X-Force). Dark Riders: in each hero turn the first thug a hero defeats costs
## two attacks. BAM! sends a thug to the next location clockwise with room; an overflow
## turns the civilians of the next location with civilians into thugs. The heroes lose
## once every location is full of thugs (Villainous Plot). Forcefields stack.

const RIDERS := "dark_riders_met"
const SHIELDS := "forcefields_used"

## Psionic Mastery: hero specials are blank until the next villain turn begins.
var psionic := false


func on_villain_turn(_g: GameController) -> void:
	psionic = false


func blocks_specials(_g: GameController, _hero: HeroState) -> bool:
	return psionic


func _hero_turn(g: GameController) -> bool:
	return g.phase in [GameController.Phase.HERO_PLAY, GameController.Phase.HERO_ACTIONS] and not g.villain.resolving


func person_cost(g: GameController, _loc: LocationState, token: String, cost: int) -> int:
	if token == Sym.THUG and _hero_turn(g) and not g.turn.get(RIDERS, false):
		return maxi(cost, 2)
	return cost


func on_thug_defeated(g: GameController, _index: int, _piece := Sym.THUG) -> void:
	if _hero_turn(g) and not g.turn.get(RIDERS, false):
		g.turn[RIDERS] = true


## Forcefields: each one in play ignores 1 damage per hero turn.
func limit_villain_damage(g: GameController, amount: int) -> int:
	if not _hero_turn(g):
		return amount
	var fields := 0
	for loc: LocationState in g.locations:
		if loc.has_active_threat() and loc.threat.id.begins_with("forcefields"):
			fields += 1
	var used := int(g.turn.get(SHIELDS, 0))
	var ignored := mini(amount, fields - used)
	if ignored <= 0:
		return amount
	g.turn[SHIELDS] = used + ignored
	g.log_msg("  Forcefields · %s ignoriert %d Schaden." % [g.villain.name, ignored])
	return amount - ignored


func effect(g: GameController, key: String, ctx: Dictionary) -> void:
	var n := g.locations.size()
	match key:
		"bam":
			for offset in range(1, n + 1):
				var i := posmod(g.villain.location + offset, n)
				if g.locations[i].free_slots() > 0:
					g.place_token(i, Sym.THUG)
					return
		"overflow":
			var origin := int(ctx.get("location", g.villain.location))
			for offset in range(1, n + 1):
				var loc: LocationState = g.locations[posmod(origin + offset, n)]
				var count := loc.count(Sym.CIVILIAN)
				if count == 0:
					continue
				for s in loc.tokens.size():
					if loc.tokens[s] == Sym.CIVILIAN:
						loc.tokens[s] = Sym.THUG
				var message := "%d Zivilist(en) in %s werden zu Handlangern." % [count, loc.name]
				g.log_msg("  " + message)
				g.cue({"kind":"notice", "title":g.villain.name, "location":loc.index, "message":message})
				return
		"psionic_mastery":
			psionic = true
			g.log_msg("  Bis zum nächsten Schurkenzug gelten alle Spezialeffekte auf Heldenkarten als leer.")
		"legacy_virus":
			var hero: HeroState = ctx.get("hero", g.active_hero())
			var title: String = ctx.threat.name if ctx.get("threat") != null else "Legacy Virus"
			var options := [{"label":"Keine Karte ziehen", "value":"skip_draw"},
				{"label":"1 Aktionssymbol der gespielten Karte ignorieren", "value":"ignore_symbol"}]
			g.ask("%s · %s wählt" % [title, hero.name], options, func(choice: String) -> void:
				g.turn[choice] = true
				g.log_msg("  %s · %s: %s." % [title, hero.name, "keine Karte ziehen" if choice == "skip_draw" else "1 Symbol ignorieren"]), hero, "option")


## Villainous Plot: every location is full of thugs.
func check_plot(g: GameController) -> void:
	if g.phase == GameController.Phase.SETUP or g.game_over:
		return
	if g.locations.all(func(l: LocationState) -> bool: return l.count(Sym.THUG) >= l.slots):
		g._lose("Alle Orte sind vollständig mit Handlangern belegt.")
