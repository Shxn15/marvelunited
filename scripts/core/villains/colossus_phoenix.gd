extends PhoenixVillain
## Colossus (Phoenix Five): his BAM! lets the villain ignore the first damage of every
## hero turn until the next villain turn; Restraining Power empties the fullest hand at
## his location; Avatar of Cyttorak strikes whoever is there when he arrives.


static func register_into(library: EffectLibrary) -> void:
	PhoenixVillain.register_shared(library)
	library.register("phoenix_armor", _armor)


## Also resolved for a later villain of the campaign (inherited BAM!).
static func _armor(g: GameController, _p: Dictionary, _ctx: Dictionary) -> void:
	var rules := g.villain.behaviour as PhoenixVillain
	if rules != null:
		rules.armored = true


func effect(g: GameController, key: String, ctx: Dictionary) -> void:
	var here := Kit.here(g, ctx)
	match key:
		"restrain":
			var most := 0
			for h: HeroState in here:
				most = maxi(most, h.hand.size())
			var options := []
			for h: HeroState in here:
				if h.hand.size() == most and most > 1:
					options.append({"label": h.name, "value": h})
			g.ask("Restraining Power · Wer behält nur 1 Handkarte?", options, Kit.discard_to_one.bind(g), null, "hero", ChoiceSpots.harm())
		"cyttorak":
			var options := []
			for h: HeroState in here:
				options.append({"label": h.name, "value": h})
			var strike := func(victim: HeroState) -> void:
				var steps := [g.damage_hero.bind(victim, 2)]
				for h: HeroState in here:
					if h != victim:
						steps.append(g.damage_hero.bind(h, 1))
				g._add_steps(steps)
			g.ask("Avatar of Cyttorak · Wer erleidet 2 Schaden? Alle anderen hier erleiden 1.", options, strike, null, "hero", ChoiceSpots.harm())
