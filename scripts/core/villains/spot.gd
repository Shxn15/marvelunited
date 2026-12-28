extends VillainBehaviour
## Spot jumps between six lettered holes, one at each location. A crisis on his dashboard takes a
## hit for him and sends him to the next letter where no hero stands.

const Kit := preload("res://scripts/core/expansion_villain_effects.gd")
const Rules := preload("res://scripts/core/villain_rules.gd")
const LETTERS := ["A", "B", "C", "D", "E", "F"]

## {letter: LocationState}
var holes := {}


func setup(g: GameController, _threats: Array, _start: int) -> void:
	var letters := LETTERS.duplicate()
	g._shuffle(letters)
	for i in mini(letters.size(), g.locations.size()):
		holes[letters[i]] = g.locations[i]
	var count := clampi(g.heroes.size(), 2, 4)
	g.crisis_tokens[g.villain] = int(g.db.villains[g.villain.id].spot_crises[str(count)])


func has_hud_counter() -> bool:
	return true


func hud_counter(g: GameController) -> String:
	return "KRISEN  %d" % int(g.crisis_tokens.get(g.villain, 0))


func dashboard_counter(g: GameController) -> Dictionary:
	return {"token":"res://assets/textures/tokens/crisis.svg", "count":int(g.crisis_tokens.get(g.villain, 0))}


func letter_at(index: int) -> String:
	for letter: String in holes:
		if holes[letter].index == index:
			return letter
	return ""


func board_markers(_g: GameController) -> Array:
	return holes.keys().map(func(letter: String) -> Dictionary:
		return {"location":holes[letter].index, "art":"spot_" + letter.to_lower(), "name":"Loch %s" % letter,
			"text":"Durch die Löcher springt Spot von Ort zu Ort."})


func movement_target(_g: GameController, card: MasterPlanCard) -> int:
	return holes[card.order[0]].index if not card.order.is_empty() and holes.has(card.order[0]) else -1


## The next letter after his own whose location passes `fits`, or -1.
func next_hole(g: GameController, fits: Callable) -> int:
	var from := LETTERS.find(letter_at(g.villain.location))
	for step in range(1, LETTERS.size()):
		var letter: String = LETTERS[(from + step) % LETTERS.size()]
		if holes.has(letter) and fits.call(holes[letter].index):
			return holes[letter].index
	return -1


## Every point of damage is resolved on its own.
func limit_villain_damage(g: GameController, amount: int) -> int:
	while amount > 0 and int(g.crisis_tokens.get(g.villain, 0)) > 0:
		amount -= 1
		g.remove_crisis(g.villain)
		g.log_msg("  Spot verliert 1 Krise statt 1 Leben.")
		var to := next_hole(g, func(i: int) -> bool: return Rules.present(g, i).is_empty())
		if to >= 0:
			g._arrive(to, 0, 1, "Durch das Loch %s" % letter_at(to))
	return amount


func on_knock_out(g: GameController, _hero: HeroState) -> bool:
	g.blind_plan()
	return false


func bam_targets(g: GameController) -> Array:
	return BamHits.only(_prey(g))


func _prey(g: GameController) -> Array:
	var here := Rules.present(g, g.villain.location)
	if not here.is_empty():
		return here
	var hole := next_hole(g, func(i: int) -> bool: return not Rules.present(g, i).is_empty())
	return Rules.present(g, hole) if hole >= 0 else []


func effect(g: GameController, key: String, ctx: Dictionary) -> void:
	match key:
		"bam":
			Kit.choose(g, _prey(g), 1)
		"overflow":
			if g.locations[ctx.location].has_passive("cant_escape") and Rules.present(g, ctx.location).is_empty():
				Kit.choose(g, g.heroes.filter(func(h: HeroState) -> bool: return not h.ko and not h.eliminated), 1)
