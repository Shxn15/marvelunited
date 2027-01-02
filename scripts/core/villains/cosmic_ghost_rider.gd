extends VillainBehaviour
## Cosmic Ghost Rider: every thug his BAM! discards fills the Punishment track (data: plot). Cosmic
## Hellfire deals damage that nothing prevents.

const Kit := preload("res://scripts/core/expansion_villain_effects.gd")

var burning := false


func hits_for_sure(_g: GameController, _hero: HeroState) -> bool:
	return burning


func effect(g: GameController, key: String, ctx: Dictionary) -> void:
	match key:
		"collect":
			var count := 0
			for i: int in [g.villain.location] + g.neighbors(g.villain.location):
				count += Kit.discard(g, g.locations[i], Sym.THUG)
			g.advance_plot(count)
		"fill_civilian", "fill_thug":
			var token := Sym.CIVILIAN if key == "fill_civilian" else Sym.THUG
			if g.locations[ctx.location].count(token) == 0:
				g.place_token(ctx.location, token)
		"hellfire":
			burning = true
			Kit.damage(g, g.heroes.filter(func(h: HeroState) -> bool: return not h.ko and not h.eliminated), 1)
			var overflowed := {}
			var drops := range(g.locations.size()).map(func(i: int) -> Callable: return g.place_token.bind(i, Sym.THUG, "", overflowed))
			g._add_steps([func() -> void: burning = false] + drops)
