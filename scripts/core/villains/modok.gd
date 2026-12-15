extends VillainBehaviour
## M.O.D.O.K. turns hero cards face down; the heroes lose when every hero card in the
## storyline is face down. He starts with "Preparation" (data: first_card) and moves
## "Psionic Powers" away from the heroes' start.


func setup(g: GameController, _threats: Array, start: int) -> void:
	var here: LocationState = g.locations[start]
	if here.has_passive("face_down"):
		var dest: LocationState = g.locations[(start + 1) % g.locations.size()]
		var swap := here.threat
		here.threat = dest.threat
		dest.threat = swap


func on_storyline_flipped(g: GameController) -> void:
	var any := false
	for entry in g.storyline:
		if entry.type == "hero":
			if not entry.get("facedown", false):
				return
			any = true
	if any:
		g._lose("Alle Heldenkarten in der Storyline sind verdeckt.")


func has_hud_counter() -> bool:
	return true


func hud_counter(g: GameController) -> String:
	return "OFFEN  %d" % g.storyline.filter(func(e: Dictionary) -> bool: return e.type == "hero" and not e.get("facedown", false)).size()
