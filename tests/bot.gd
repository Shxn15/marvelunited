extends RefCounted
## Deterministic test bot shared by sim_test.gd and replay_test.gd.
## Changing its scoring changes every recorded replay digest.

## Einfacher Bot: bevorzugt Schurke > Bedrohung > Handlanger/Zivilisten > Spezial > sinnvolle Bewegung.
static func choose(game: GameController, actions: Array, rng: RandomNumberGenerator) -> Dictionary:
	var best: Dictionary = actions[0]
	var best_score := -1000.0
	for a in actions:
		var score := rng.randf()
		match a["kind"]:
			"play":
				var c: HeroCard = game.active_hero().hand[a["index"]]
				score += c.symbols.size() * 2 + (1 if c.has_special() else 0)
			"attack_villain", "six_attack", "attack_companion":
				score += 100
			"weak_spot", "reveal_threat", "clear_crisis", "free_hostage":
				score += 80
			"threat", "attack_rider":
				score += 60
			"attack_thug", "rescue":
				score += 50
			"special":
				score += 40
			"move":
				var l: LocationState = game.locations[a["to"]]
				score += 10 + l.tokens.size() * 3 + (8 if l.has_active_threat() else 0)
				if game.six and l.occupied:
					score += 62
				if game.can_damage_villain():
					var n := game.locations.size()
					var d_now: int = absi(game.active_hero().location - game.villain.location)
					var d_new: int = absi(int(a["to"]) - game.villain.location)
					d_now = mini(d_now, n - d_now)
					d_new = mini(d_new, n - d_new)
					if d_new < d_now:
						score += 70
			"end_turn":
				score += 5 if a["use_location"] else 0
		if score > best_score:
			best_score = score
			best = a
	return best
