class_name MatchStats
extends RefCounted
## Bookkeeping for the end-of-match summary (WIP): damage and K.O.s per hero, counted
## where HeroDamage applies them, kept in GameState.stats. It changes no rule, log or
## cue; a loaded game rebuilds it by replaying the journal, an undo restores it.


static func on_damage(g: GameController, hero: HeroState, amount: int) -> void:
	_row(g, hero).damage += amount


static func on_knock_out(g: GameController, hero: HeroState) -> void:
	_row(g, hero).ko += 1


## {"damage", "ko", "cards"} for one hero; cards counts the hero's cards in the storyline.
static func hero_row(g: GameController, hero: HeroState) -> Dictionary:
	var row: Dictionary = _row(g, hero).duplicate()
	row.cards = g.storyline.filter(func(e: Dictionary) -> bool: return e.type == "hero" and e.hero == hero).size()
	return row


## Everything the summary shows, read from the match.
static func summary(g: GameController) -> Dictionary:
	var heroes := []
	for hero in g.heroes:
		var row := hero_row(g, hero)
		row.hero = hero
		heroes.append(row)
	return {"won": g.won, "reason": g.game_over_reason, "seconds": int(g.elapsed_ms() / 1000.0),
		"missions": g.missions.duplicate(true), "heroes": heroes, "thugs": g.defeated_total,
		"rescued": g.rescued_total, "villain_health": g.villain.health, "villain_max": g.villain.max_health}


static func _row(g: GameController, hero: HeroState) -> Dictionary:
	if not g.stats.has(hero.index):
		g.stats[hero.index] = {"damage": 0, "ko": 0}
	return g.stats[hero.index]
