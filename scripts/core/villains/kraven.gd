extends VillainBehaviour


func on_knock_out(g: GameController, _hero: HeroState) -> bool:
	if g.heroes.all(func(h): return h.knocked_out()):
		g._lose("Kraven hat alle Helden gleichzeitig K.O. geschlagen.")
	else:
		g.request_plan()
	return true


func effect(g: GameController, key: String, _ctx: Dictionary) -> void:
	if key != "hunt":
		return
	var options := []
	for h in g.heroes:
		if not h.ko and g.crisis_tokens.has(h):
			options.append({"label":"%s · %d Schaden" % [h.name, g.crisis_tokens[h]],"value":h})
	var choose := func(hero: HeroState): g.damage_hero(hero, int(g.crisis_tokens[hero]))
	g.ask("Kraven · Helden mit Krisen wählen", options, choose, null, "hero", ChoiceSpots.harm().merged({"question":"Wer erleidet Schaden für seine Krisen?"}))
