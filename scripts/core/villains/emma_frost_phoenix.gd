extends PhoenixVillain
## Emma Frost (Phoenix Five): crisis tokens make heroes play a random card (data:
## hero_crisis_play). Her BAM! and overflow hand them out, Hunger for Power heals her for
## the threats around her, I Know Your Sins removes the top card of every hero deck.


static func register_into(library: EffectLibrary) -> void:
	library.register("phoenix_telepathy", _telepathy)


## BAM!: each hero with the villain and one hero at each neighbour. Also inherited.
static func _telepathy(g: GameController, _p: Dictionary, _ctx: Dictionary) -> void:
	for h: HeroState in Rules.present(g, g.villain.location):
		g._add_steps([g.add_crisis.bind(h)])
	for i: int in g.neighbors(g.villain.location):
		g._add_steps([func() -> void: Kit.choose(g, Rules.present(g, i), 1, true)])


func effect(g: GameController, key: String, ctx: Dictionary) -> void:
	match key:
		"overflow":
			for h: HeroState in Kit.here(g, ctx):
				g._add_steps([g.add_crisis.bind(h)])
		"hunger":
			var threats := 0
			for i: int in [g.villain.location] + g.neighbors(g.villain.location):
				threats += int(g.locations[i].has_active_threat())
			gain_health(g, threats, "Hunger for Power")
		"sins":
			for h: HeroState in g.heroes:
				if h.eliminated:
					continue
				var card: HeroCard = h.deck.draw()
				if card != null:
					h.removed.append(card)
					g.log_msg("  %s verliert \"%s\" für den Rest der Partie." % [h.name, card.name])
