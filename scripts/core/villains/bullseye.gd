extends VillainBehaviour
## Bullseye: K.O. markers count towards the defeat (data: ko_limit); no BAM! follows.
const Kit := preload("res://scripts/core/expansion_villain_effects.gd")
const Rules := preload("res://scripts/core/villain_rules.gd")


func on_knock_out(_g: GameController, _hero: HeroState) -> bool:
	return true


## Effect ops only this villain uses (listed in VillainEffects.VILLAIN_RULES).
static func register_into(library: EffectLibrary) -> void:
	library.register("lose_overflow", _op_lose_overflow)


static func _op_lose_overflow(g: GameController, _p: Dictionary, ctx: Dictionary) -> void:
	var loc := Kit.location(g, ctx)
	g._lose("Überlauf gegen Bullseye in %s." % loc.name)
