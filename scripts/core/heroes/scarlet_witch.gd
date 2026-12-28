extends RefCounted
## Scarlet Witch: special abilities (effect ops in data/heroes/scarlet_witch.json).
## Shared helpers live in HeroEffects; registered by HeroEffects.register_into.


static func register_into(library: EffectLibrary) -> void:
	library.register("psionic_field", _psionic_field, true)
	library.register("chaos_magic", _chaos_magic)


static func _psionic_field(game: GameController, _p: Dictionary, _ctx: Dictionary) -> void:
	game.next_psionic_field = true
	game.effect_titles["psionic_field"] = "Psionic Energy Field"


static func _chaos_magic(game: GameController, _p: Dictionary, ctx: Dictionary) -> void:
	var hero: HeroState = ctx.hero
	var options := []
	for other in game.heroes:
		if (other == hero and game.commander == null) or other.ko or other.eliminated or other.hand.is_empty():
			continue
		if game.storyline.any(func(entry): return entry.get("hero") == other and not entry.get("facedown", false)):
			options.append({"label":other.name,"value":other})
	options.append({"label":"Kein Tausch","value":null})
	var choose_hero := func(other):
		if other != null:
			HeroEffects._swap_hand_story(game, other, "Chaos Magic", false)
	game.ask("Chaos Magic · Anderen Helden wählen", options, choose_hero, hero, "hero", {"question":"Welcher Held tauscht?"})
