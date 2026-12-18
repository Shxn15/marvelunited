extends RefCounted
## Small tables for the hero card tests (new_heroes_test, hero_batch_two_test): the hero
## with card `number` in hand plus Iron Man, six empty test locations, Ultron at 5.


static func fixture(db: ContentDB, id: String, number: int) -> GameController:
	var g := GameController.new()
	g.db = db
	g.effects = EffectLibrary.new()
	g.villain = VillainState.new()
	g.villain.name = "Ultron"
	g.villain.location = 5
	g.villain.deck = Deck.new()
	g.villain_damageable = true
	for i in 6:
		var loc := LocationState.new()
		loc.index = i
		loc.name = "Testort %d" % i
		g.locations.append(loc)
	var hero := HeroState.from_dict(db.heroes[id], 0)
	var other := HeroState.from_dict(db.heroes["iron_man"], 1)
	other.draw_cards(3)
	g.heroes = [hero, other]
	var c: HeroCard = hero.deck.cards[number - 1]
	hero.deck.cards.erase(c)
	hero.hand.append(c)
	hero.draw_cards(2)
	g.phase = GameController.Phase.HERO_PLAY
	return g

## Answers the waiting choice with the option of `value`.
static func choose_value(g: GameController, value: Variant) -> void:
	for i in g.pending.options.size():
		if g.pending.options[i].value == value:
			g.resolve_choice(i)
			return
	assert(false, "Expected choice: %s" % str(value))
