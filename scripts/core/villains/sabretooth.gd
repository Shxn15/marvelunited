extends VillainBehaviour
## Sabretooth hunts one hero. The starting hero holds the Hunted token; when the hunted
## hero is knocked out, the token passes to the next hero in play order before the BAM!.
## The heroes lose when it comes back to the starting hero (in a two-hero game only the
## second time). Any other K.O. adds a face-down master plan as well.

const Kit := preload("res://scripts/core/expansion_villain_effects.gd")
const Rules := preload("res://scripts/core/villain_rules.gd")

var hunted := 0
var start_hero := 0
var returns := 0


func setup(g: GameController, _threats: Array, _start: int) -> void:
	hunted = g.current_hero
	start_hero = hunted
	g.log_msg("  %s ist der gejagte Held." % hunted_hero(g).name)


func hunted_hero(g: GameController) -> HeroState:
	return g.heroes[hunted] if hunted >= 0 and hunted < g.heroes.size() else null


func movement_target(g: GameController, _card: MasterPlanCard) -> int:
	var h := hunted_hero(g)
	return h.location if h != null and not h.away else -1


func on_knock_out(g: GameController, hero: HeroState) -> bool:
	if hero.index != hunted:
		g.log_msg("  K.O. ohne Hunted-Marker · ein Masterplan wird verdeckt angelegt.")
		g.blind_plan()
		return false
	var next := hunted
	for step in range(1, g.heroes.size() + 1):
		next = (hunted + step) % g.heroes.size()
		if not g.heroes[next].eliminated:
			break
	hunted = next
	g.log_msg("  Der Hunted-Marker geht an %s." % hunted_hero(g).name)
	if hunted == start_hero:
		returns += 1
		if g.heroes.size() != 2 or returns >= 2:
			g._lose("Der Hunted-Marker ist zum Startspieler zurückgekehrt.")
			return true
		g.log_msg("  Zwei Helden · beim nächsten Mal verliert ihr.")
	return false


func bam_targets(g: GameController) -> Array:
	var here := Rules.present(g, g.villain.location)
	var prey := hunted_hero(g)
	return [prey] if prey in here else BamHits.only(here)


func effect(g: GameController, key: String, ctx: Dictionary) -> void:
	var loc: LocationState = Kit.location(g, ctx)
	match key:
		"bam":
			var here := Kit.here(g, ctx)
			var prey := hunted_hero(g)
			if prey != null and prey in here:
				g.damage_hero(prey, 2)
			else:
				Kit.choose(g, here, 2)
		"overflow":
			var prey := hunted_hero(g)
			if prey != null and not prey.ko:
				g.damage_hero(prey, 1)
		"regenerate":
			g.log_msg("  Regenerative Factor wirkt, solange die Karte offen in der Storyline liegt.")
		"killing_spree":
			Kit.discard_civilians(g, loc, -1)
			for i in g.neighbors(loc.index):
				g._add_steps([Kit.choose.bind(g, Rules.present(g, i), 1)])


## Regenerative Factor: +1 life per face-up card at the end of his turn, up to the start.
func on_villain_turn_end(g: GameController) -> void:
	var cards := _regen_cards(g)
	var healed := mini(cards, g.villain.max_health - g.villain.health)
	if healed > 0:
		g.villain.health += healed
		g.log_msg("  Regenerative Factor · Sabretooth erhält %d Leben (%d/%d)." % [healed, g.villain.health, g.villain.max_health])


func _regen_cards(g: GameController) -> int:
	var count := 0
	for entry: Dictionary in g.storyline:
		if entry.type == "villain" and not entry.get("facedown", false):
			for e: Dictionary in entry.card.special_effects:
				if e.get("rule") == "regenerate":
					count += 1
	return count


func has_hud_counter() -> bool:
	return true


func hud_counter(g: GameController) -> String:
	var h := hunted_hero(g)
	return "ZIEL  %s" % h.name.to_upper() if h != null else ""


func board_markers(_g: GameController) -> Array:
	return [{"hero": hunted, "art": "hunted"}]
