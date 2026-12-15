extends RefCounted
## Shang-Chi: special abilities (effect ops in data/heroes/shang_chi.json).
## Shared helpers live in HeroEffects; registered by HeroEffects.register_into.


static func register_into(library: EffectLibrary) -> void:
	library.register("double_previous_attack", _double_previous_attack)


static func _double_previous_attack(game: GameController, _p: Dictionary, ctx: Dictionary) -> void:
	var previous: Dictionary = game.previous_hero_entry(game.storyline.size() - 1)
	var symbols: Array = game.story_symbols(previous)
	var extra := symbols.count(Sym.ATTACK)
	if extra > 0:
		HeroEffects._bonus_actions(game, {"tokens":{Sym.ATTACK:extra}}, ctx)
