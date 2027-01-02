extends SceneTree
## Super Villain on the screen: the rule in the selection and the page before the match (VillainDeal,
## DealPart), the secret page of the villain at the PC (VillainDesk) and on a phone, and that nobody
## else's phone is told what he holds.

const Fixture := preload("res://tests/base_match.gd")
const Fake := preload("res://tests/tv_phone.gd")
const View := preload("res://scripts/tv/controller_view.gd")

var main: Node
var menu: Node
var view: View
var g: GameController
var hud: Hud


func _init() -> void:
	run.call_deferred()


func run() -> void:
	WipSettings.use_defaults()
	main = load("res://scenes/main.tscn").instantiate()
	root.add_child(main)
	current_scene = main
	menu = main._selection
	view = main._tv.view
	Fixture.select(menu)
	menu.enter_mode("play")
	menu.get_node("MainMenu").hide()
	for i in 4:
		await process_frame
	_check_rule()
	_check_deal()
	_check_leader()
	var villain := Fake.new(view)
	var hero := Fake.new(view)
	_check_phones_before(villain, hero)
	await _start(hero)
	_check_phones(villain, hero)
	_check_only_villain(villain, hero)
	_check_desk(villain)
	print("SUPER_VILLAIN_UI_OK")
	quit()


# ---------------------------------------------------------------- before the match

func _check_rule() -> void:
	menu._set_count(2)
	for id: String in ["silk", "hulk"]:
		menu.pick(id)
	menu._choose_villain("ultron")
	assert(menu.launch_words() == "SPIELEN" and not menu.villain_led())
	menu.set_challenges({"super_villain":true})
	# Only somebody a player can lead stays an opponent.
	assert(menu.villain_led() and SuperVillain.fits(menu._db.villains[menu._villain]) and menu.launch_words() == "WEITER")
	assert(menu.standing("villain").size() == 15 and RulesBoard.active(menu.challenges()) == 1)
	menu._choose_villain("magneto")
	menu._choose_villain("ultron")
	menu._refresh()
	assert(SuperVillain.fits(menu._db.villains[menu._villain]))
	menu._mode = "training"
	assert(not menu.villain_led() and menu.standing("villain").size() > 12)
	menu._mode = "play"
	menu._choose_villain("magneto")


func _part() -> DealPart:
	return menu.screen.helpers._deal


func _check_deal() -> void:
	menu._launch()
	var deal: VillainDeal = menu.dealing
	var part := _part()
	assert(menu.screen.helpers.dealing() and part.visible and not menu._launching)
	assert(deal.heroes == ["silk", "hulk"] and deal.locations.size() == 6 and deal.dealt.size() == 4 and deal.spare.size() == 1)
	assert(deal.leader == VillainDeal.PC and not deal.has_phones() and not part.has_node("Leader"))
	# Nothing secret is open by itself, and without three cards there is no match.
	assert(deal.dealt.all(func(id: String) -> bool: return not part.has_node(id)) and not part.has_node(deal.hero_cards.silk[0]))
	assert((part.get_node("Play") as Button).disabled)
	menu._launch(true)
	assert(not menu._launching)
	(part.get_node("TurnFoe") as Button).pressed.emit()
	for id: String in deal.dealt.slice(0, 3):
		(part.get_node(id) as Button).pressed.emit()
	assert(deal.ready() and (part.get_node(deal.dealt[3]) as Button).disabled and not (part.get_node("Play") as Button).disabled)
	deal.toggle(deal.dealt[3])
	assert(deal.kept == deal.dealt.slice(0, 3))
	(part.get_node("TurnFoe") as Button).pressed.emit()
	assert(not part.has_node(deal.dealt[0]))
	# Tokens go round, and two cards change places.
	(part.get_node("TurnAid") as Button).pressed.emit()
	var given: int = menu._db.villains.magneto.super_villain_tokens.size()
	(part.get_node("silk_0") as Button).pressed.emit()
	assert(_count(deal, "silk") == given / 2 - 1 and _count(deal, "hulk") == given / 2 + 1)
	var before: String = deal.hero_cards.hulk[0]
	var left: String = deal.spare[0]
	(part.get_node(before) as Button).pressed.emit()
	(part.get_node(left) as Button).pressed.emit()
	assert(deal.hero_cards.hulk == [left] and deal.spare == [before])
	(part.get_node("Start4") as Button).pressed.emit()
	assert(deal.settings().start == 4)
	# Back and forth deals nothing new; another team does.
	var cards := deal.dealt.duplicate()
	menu.screen.step_back()
	assert(not menu.screen.helpers.covers())
	menu._launch()
	assert(deal.dealt == cards and deal.start == 4 and deal.ready())
	# His own place, which nobody chooses.
	menu.screen.step_back()
	menu._choose_villain("doctor_doom")
	menu._launch()
	assert(deal.start == -1 and deal.locations[0] == "latveria" and not deal.settings().has("start") and not deal.ready())
	menu.screen.step_back()
	menu._choose_villain("morlun")
	menu._launch()
	assert(deal.locations[0] == "loomworld" and deal.locations[3] == "sims_tower")
	menu.screen.step_back()
	menu._choose_villain("magneto")
	menu._launch()


static func _count(deal: VillainDeal, hero: String) -> int:
	return deal.tokens[hero].values().reduce(func(sum: int, n: int) -> int: return sum + n, 0)


func _check_leader() -> void:
	var deal: VillainDeal = menu.dealing
	deal.show_phones([1, 2, 3], [1, 3])
	assert(deal.leader == 2 and _part().has_node("Leader") and not _part().has_node("TurnFoe"))
	deal.next_leader()
	assert(deal.leader == 3)
	deal.next_leader()
	assert(deal.leader == VillainDeal.PC)
	deal.show_phones([1, 2, 3], [1, 3])
	assert(deal.leader == VillainDeal.PC, "What was chosen stays")
	deal.next_leader()
	deal.show_phones([], [])
	assert(deal.leader == VillainDeal.PC and deal.leader_name() == "")


func _check_phones_before(villain: Fake, hero: Fake) -> void:
	var deal: VillainDeal = menu.dealing
	view.seats.chosen = {"silk":2, "hulk":2}
	view.invalidate()
	var state := villain.state()
	assert(deal.leader == 1 and view.seats.villain == 1)
	state = villain.state()
	assert(state.page == "deal" and state.scheme.cards.size() == 4 and state.scheme.kept.is_empty() and state.next == "")
	var other := hero.state()
	assert(other.page == "deal" and not other.has("scheme") and not JSON.stringify(other).contains(SuperVillain.title(deal.dealt[0])))
	assert(not hero.tap(state.scheme.cards[0].k))
	for i in 3:
		assert(villain.tap(state.scheme.cards[i].k))
	assert(deal.ready() and villain.state().scheme.kept.size() == 3 and hero.state().next == "next")


func _start(hero: Fake) -> void:
	main.animate_turns = false
	main.animate_setup = false
	main.setup_seed = 16
	assert(hero.tap("next"))
	for i in 4:
		await process_frame
	g = main.game
	hud = main.hud
	hud.banner.finish()
	var deal: VillainDeal = menu.dealing if is_instance_valid(menu) else null
	assert(g.super_villain != null and hud.villain_desk != null and (deal == null or g.locations[0].id == deal.locations[0]))
	for i in 240:
		if not g.waiting and not g.pending.is_empty():
			break
		if main.playback != null and main.playback.can_skip():
			main.playback.skip_step()
		await process_frame


# ---------------------------------------------------------------- in the match

func _page(phone: Fake) -> Dictionary:
	view.invalidate()
	return phone.state()


## The villain is asked for his plan again, with this hand.
func _ask_villain() -> void:
	g.pending = {}
	g._queue.clear()
	g.waiting = false
	g.phase = GameController.Phase.VILLAIN
	g.storyline.clear()
	g.super_villain.hand.assign(g.super_villain.hand.slice(0, 2))
	g.super_villain.cards = ["flexible_plans", "now_you_see_me", "nasty_surprise"]
	g.villain.first_card = ""
	g.super_villain.play(g)
	g.changed.emit()


func _check_phones(villain: Fake, hero: Fake) -> void:
	assert(view.seats.of_phone(hero.phone) == [0, 1] and view.seats.of_phone(villain.phone).is_empty() and view.remote)
	_ask_villain()
	assert(SuperVillain.secret(g.pending) and hud.villain_desk.present(g))
	var state := _page(villain)
	assert(state.mode == "scheme" and state.lead and not state.scheme.veil and state.scheme.plans.size() == 3 and state.scheme.cards.size() == 3)
	assert(not state.scheme.ways.keys().any(func(way: String) -> bool: return way.ends_with("|nasty_surprise")), "That one waits for the end of a hero turn")
	assert(hud.villain_desk.phone == "HANDY 1" and not hud.villain_desk._shade.visible and not hud.villain_desk._canvas.has_node("Go"))
	# The others learn that he thinks, not what about.
	var other := _page(hero)
	var told := JSON.stringify(other)
	assert(other.mode == "villain" and other.turn.by == "HANDY 1" and not other.has("plot") and not other.has("scheme"))
	assert(not told.contains(SuperVillain.title("flexible_plans")) and not told.contains(state.scheme.plans[0].pic))
	assert(other.aid.cards.size() == 2 and not JSON.stringify(state).contains(SuperVillain.title(g.super_villain.hero_cards[0][0])))
	assert(not hero.tap(state.scheme.ways["0|"]))
	assert(villain.tap(state.scheme.ways["1|flexible_plans"]) and g.super_villain.now == "flexible_plans" and g.super_villain.cards.size() == 2)
	# What happens with an open card is asked in the open, but still him.
	assert(g.pending.is_empty() or g.pending.side == "villain")
	g.waiting = false
	g.pending = {}
	g._queue.clear()
	SuperVillainCards.begin(g, g.super_villain)
	g.changed.emit()
	assert(_page(villain).mode == "ask" and _page(hero).mode == "villain" and hud.villain_desk.present(g) == false)
	# A question to a hero is none of his business.
	g.pending = {}
	g.ask("Wer erhält eine Krise?", g.heroes.map(func(h: HeroState) -> Dictionary: return {"label": h.name, "value": h}), func(_h: HeroState) -> void: pass, null, "hero")
	g.changed.emit()
	assert(_page(villain).mode == "villain" and _page(hero).mode == "ask")
	g.pending = {}
	g._queue.clear()
	# His phone is gone: another one steps in, behind the veil.
	_ask_villain()
	villain.leave(20000)
	other = _page(hero)
	assert(other.mode == "scheme" and other.scheme.veil)
	villain.come_back()
	assert(_page(hero).mode == "villain" and _page(villain).mode == "scheme")


## The only phone leads the villain: the heroes keep the mouse and their hand at the PC.
func _check_only_villain(villain: Fake, hero: Fake) -> void:
	hero.leave(20000)
	view.seats.at.clear()
	view.attach(null, hud, main.playback)
	assert(view.seats.only_villain() and not view.remote and hud.banner.hand_over)
	var state := _page(villain)
	assert(state.mode == "scheme" and state.lead and state.own.is_empty() and "lead" in state.menu)
	g.pending = {}
	g._queue.clear()
	g.phase = GameController.Phase.HERO_PLAY
	g.changed.emit()
	state = _page(villain)
	assert(state.mode == "wait" and state.turn.by == "AM PC" and state.plot.plans.size() == g.super_villain.hand.size())
	# He gives the villain back to the PC and plays the heroes instead.
	assert(villain.tap("lead") and view.seats.villain == 0 and view.remote and view.seats.of_phone(villain.phone) == [0, 1])
	assert(hud.villain_desk.phone == "" and not _page(villain).has("lead"))


func _check_desk(villain: Fake) -> void:
	_ask_villain()
	var desk := hud.villain_desk
	assert(_page(villain).mode == "villain" and _page(villain).turn.by == "AM PC")
	assert(desk.visible and desk.page == VillainDesk.Page.VEIL and desk._shade.visible and not desk._canvas.has_node("Plan0"))
	assert(not hud._decision.visible and not hud.choice_stage.open)
	(desk._canvas.get_node("Go") as Button).pressed.emit()
	assert(desk._canvas.has_node("Plan2") and (desk._canvas.get_node("nasty_surprise") as Button).disabled)
	desk._pick_card("flexible_plans")
	desk._pick_plan(2)
	assert(desk._card == "flexible_plans" and desk.choice.way(2, "flexible_plans") >= 0)
	desk._turn(VillainDesk.Page.TABLE)
	assert(not desk._shade.visible and not desk._canvas.has_node("Plan0"), "Nothing secret beside the table")
	desk._turn(VillainDesk.Page.CARDS)
	var plan: MasterPlanCard = g.super_villain.hand[2]
	(desk._canvas.get_node("Go") as Button).pressed.emit()
	assert(plan not in g.super_villain.hand and "flexible_plans" not in g.super_villain.cards)
	g.pending = {}
	g._queue.clear()
	g.waiting = false
	# At the end of a hero turn he can pass without a look at his cards.
	g.super_villain.cards = ["terror_in_the_streets"]
	for loc: LocationState in g.locations:
		loc.tokens.clear()
	g.super_villain.after_hero(g)
	desk._answered = -VillainDesk.STILL
	g.changed.emit()
	assert(desk.visible and desk.page == VillainDesk.Page.VEIL)
	(desk._canvas.get_node("Skip") as Button).pressed.emit()
	assert(g.pending.is_empty() and g.super_villain.cards.size() == 1)
	# The cards of the heroes lie face down until somebody holds one.
	hud.side_cards.refresh(g)
	assert(SideCards.held(g).size() == 2 and not hud.side_cards._front.visible)
	hud.side_cards.look(SideCards.held(g)[0][1])
	assert(hud.side_cards._front.visible)
	hud.side_cards.look("")
	assert(not hud.side_cards._front.visible)
