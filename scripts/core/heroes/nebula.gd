extends RefCounted
## Nebula: special abilities (effect ops in data/heroes/nebula.json).
## Shared helpers live in HeroEffects; registered by HeroEffects.register_into.


static func register_into(library: EffectLibrary) -> void:
	library.register("electroshock_batons", _electroshock_batons)
	library.register("image_projection", _image_projection)


static func _electroshock_batons(game: GameController, _p: Dictionary, ctx: Dictionary) -> void:
	var hero: HeroState = ctx.hero
	var steps := []
	for i in game.neighbors(hero.location):
		steps.append(HeroEffects._attack.bind(game, hero, i, 1))
	game._add_steps(steps)


static func _image_projection(game: GameController, _p: Dictionary, _ctx: Dictionary) -> void:
	var steps := []
	for hero in game.heroes:
		steps.append(HeroEffects._swap_hand_story.bind(game, hero, "Image Projection", true))
	steps.append(_remove_top_real_plan.bind(game))
	game._add_steps(steps)


static func _remove_top_real_plan(game: GameController) -> void:
	if game.villain.protected_plan_deck:
		return
	for i in game.villain.deck.size():
		var card: MasterPlanCard = game.villain.deck.cards[i]
		if not game.gauntlet.marker(card):
			# Do not reveal a previously hidden card when it is removed.
			game.villain.deck.cards.remove_at(i)
			game.log_msg("  Image Projection · Ein Masterplan wird aus dem Spiel entfernt.")
			return
