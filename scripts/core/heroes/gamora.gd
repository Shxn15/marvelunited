extends RefCounted
## Gamora: special abilities (effect ops in data/heroes/gamora.json).
## Shared helpers live in HeroEffects; registered by HeroEffects.register_into.


static func register_into(library: EffectLibrary) -> void:
	library.register("gamora_token_bonus", _gamora_token_bonus)


static func _gamora_token_bonus(game: GameController, _p: Dictionary, _ctx: Dictionary) -> void:
	if game.turn.get("gamora_bonus", false):
		return
	game.turn["gamora_bonus"] = true
	var spent: Dictionary = game.turn.get("token_spent", {})
	game.turn.pool[Sym.ATTACK] += int(spent.get(Sym.ATTACK, 0)) + int(spent.get(Sym.WILD, 0))
	game.log_msg("  Gamora erhält für verbrauchte Angriffs- und Joker-Marker zusätzliche Angriffsaktionen.")
