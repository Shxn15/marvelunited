extends RefCounted
## She-Hulk: special abilities (effect ops in data/heroes/she_hulk.json).
## Shared helpers live in HeroEffects; registered by HeroEffects.register_into.


static func register_into(library: EffectLibrary) -> void:
	library.register("transformation", _transformation)


static func _transformation(game: GameController, _p: Dictionary, ctx: Dictionary) -> void:
	var amount := 1
	for entry in game.storyline:
		if entry.get("type") == "hero" and not entry.get("facedown", false):
			var card: HeroCard = entry.card
			if card.name == "Transformation":
				amount += 1
	HeroEffects._bonus_actions(game, {"tokens":{Sym.ATTACK:amount}}, ctx)
