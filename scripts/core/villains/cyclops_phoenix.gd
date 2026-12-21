extends PhoenixVillain
## Cyclops (Phoenix Five): overflow heals him beyond his start value; Only the Guilty Run
## hits everyone who is not at his location; Phoenix Power pushes the heroes away.


func _opposite(g: GameController) -> int:
	return posmod(g.villain.location + g.locations.size() / 2, g.locations.size())


func effect(g: GameController, key: String, _ctx: Dictionary) -> void:
	match key:
		"gain_health":
			gain_health(g, 1, "Überlauf")
		"guilty":
			for h: HeroState in g.heroes:
				if not h.ko and not h.eliminated and h.location != g.villain.location:
					g._add_steps([g.damage_hero.bind(h, 2 if h.location == _opposite(g) else 1)])
		"phoenix_power":
			for h: HeroState in g.heroes:
				if not h.ko and not h.eliminated:
					g._add_steps([_push.bind(g, h)])
			g._add_steps([func() -> void: Kit.damage(g, Rules.present(g, _opposite(g)), 1)])


## One location away from Cyclops. Next to him there is one way, at his own location two;
## a hero at the opposite location cannot get any farther away and stays.
func _push(g: GameController, h: HeroState) -> void:
	var n := g.locations.size()
	var distance := posmod(h.location - g.villain.location, n)
	if distance == 0:
		Rules.choose_place(g, g.neighbors(h.location), "Phoenix Power · Wohin wird %s bewegt?" % h.name, func(i: int) -> void: g.move_hero(h, i))
	elif distance * 2 != n:
		g.move_hero(h, posmod(h.location + (1 if distance * 2 < n else -1), n))
