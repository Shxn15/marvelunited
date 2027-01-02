class_name VillainEffects
extends RefCounted
## Registers the effect ops of single villains: each listed rule file has a static
## register_into(library) (like the heroes in HeroEffects.HERO_RULES). Ops several
## villains share live in expansion_villain_effects.gd and gauntlet_effects.gd.
## The helpers below keep markers, damage choices and K.O. consequences in order.

const VILLAIN_RULES := [
	preload("res://scripts/core/villains/baron_zemo.gd"),
	preload("res://scripts/core/villains/black_dwarf.gd"),
	preload("res://scripts/core/villains/bullseye.gd"),
	preload("res://scripts/core/villains/carnage.gd"),
	preload("res://scripts/core/villains/colossus_phoenix.gd"),
	preload("res://scripts/core/villains/corvus_glaive.gd"),
	preload("res://scripts/core/villains/doctor_doom.gd"),
	preload("res://scripts/core/villains/super_skrull.gd"),
	preload("res://scripts/core/villains/superior_spider_man.gd"),
	preload("res://scripts/core/villains/dormammu.gd"),
	preload("res://scripts/core/villains/ebony_maw.gd"),
	preload("res://scripts/core/villains/emma_frost_phoenix.gd"),
	preload("res://scripts/core/villains/green_goblin.gd"),
	preload("res://scripts/core/villains/hela.gd"),
	preload("res://scripts/core/villains/kang.gd"),
	preload("res://scripts/core/villains/killmonger.gd"),
	preload("res://scripts/core/villains/immortus.gd"),
	preload("res://scripts/core/villains/kingpin.gd"),
	preload("res://scripts/core/villains/loki.gd"),
	preload("res://scripts/core/villains/maestro.gd"),
	preload("res://scripts/core/villains/magneto.gd"),
	preload("res://scripts/core/villains/modok.gd"),
	preload("res://scripts/core/villains/proxima_midnight.gd"),
	preload("res://scripts/core/villains/red_skull.gd"),
	preload("res://scripts/core/villains/rhino.gd"),
	preload("res://scripts/core/villains/taskmaster.gd"),
	preload("res://scripts/core/villains/thanos.gd"),
	preload("res://scripts/core/villains/ultron.gd"),
	preload("res://scripts/core/villains/venom.gd"),
]


static func register_into(library: EffectLibrary) -> void:
	for rules in VILLAIN_RULES:
		rules.register_into(library)


static func present(game: GameController, index: int) -> Array:
	return game.heroes_at(index).filter(func(h): return not h.ko)


static func discard_people(game: GameController, loc: LocationState, civilians_only: bool) -> void:
	var count := loc.count(Sym.CIVILIAN) if civilians_only else loc.tokens.size()
	if count == 0:
		return
	if civilians_only:
		loc.tokens = loc.tokens.filter(func(t): return t != Sym.CIVILIAN)
	else:
		loc.tokens.clear()
	# Ablegen zählt weder als Rettung noch als besiegter Handlanger.
	var message := "%d %s entfernt" % [count, "Zivilisten" if civilians_only else "Personenmarker"]
	game.log_msg("  %s · %s." % [loc.name, message])
	game.cue({"kind":"discard_tokens", "location":loc.index, "message":message})


