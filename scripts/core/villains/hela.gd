extends VillainBehaviour
## Hela starts on her dashboard and enters at the location of the hero with the most
## cards in hand. While she is away, a K.O. or BAM! brings her in.

const Rules := preload("res://scripts/core/villain_rules.gd")


func setup(g: GameController, _threats: Array, _start: int) -> void:
	g.villain.in_play = false


func on_knock_out(g: GameController, _hero: HeroState) -> bool:
	if g.heroes.all(func(hero: HeroState) -> bool: return hero.ko):
		g._lose("Alle Helden sind gleichzeitig K.O.")
		return true
	if not g.villain.in_play:
		g._add_steps([enter.bind(g)])
		return true
	return false


func bam_while_absent(g: GameController) -> bool:
	enter(g)
	return true


func has_hud_counter() -> bool:
	return true


func enter(g: GameController) -> void:
	Rules.most_cards(g, func(index: int) -> void:
		g.villain.in_play = true
		g.villain.location = index
		g.log_msg("  Hela betritt " + g.locations[index].name + ".")
		g._add_steps([g.trigger_bam.bind(false)]))
