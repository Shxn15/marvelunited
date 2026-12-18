extends SceneTree
## Statistics: totals, streaks, rank, achievements and old history rows, plus the
## screen opening every page with and without matches.

const Screen := preload("res://scripts/view/stats/stats_screen.gd")


func _row(won: bool, heroes: Array, villain: String, seconds: int, extra := {}) -> Dictionary:
	var r := {"id": str(randi()), "date": "2026-12-17T20:15:00", "heroes": heroes, "villain": villain,
		"locations": ["shield_hq"], "won": won, "seconds": seconds, "thugs": 5, "rescued": 4}
	r.merge(extra, true)
	return r


func _run() -> void:
	# Rows from before the statistics screen lack missions, reason and team.
	var old := _row(true, ["iron_man", "hulk"], "ultron", 1500)
	var rows := MatchStats.normalize([old, _row(true, ["iron_man", "thor", "hulk", "black_widow"], "red_skull", 800, {"missions": 3}),
		_row(false, ["hulk", "thor"], "ultron", 2000, {"reason": "Das Masterplan-Deck ist leer."}),
		_row(true, ["iron_man", "thor"], "loki", 1200), _row(true, ["iron_man", "thor"], "ultron", 1100)])
	assert(rows[0].missions == 0 and rows[0].team == 2 and rows[0].reason.is_empty())
	var t := MatchStats.totals(rows)
	assert(t.matches == 5 and t.wins == 4 and t.losses == 1 and roundi(t.rate) == 80)
	assert(t.best_streak == 2 and t.current_streak == 2)
	assert(t.fastest_win == 800 and t.villains_beaten == 3 and t.heroes_played == 4)
	assert(t.duo_wins == 3 and t.squad_wins == 1 and t.missions == 3)
	var ranking := MatchStats.hero_ranking(rows)
	assert(ranking[0].id == "thor" and ranking[0].seconds == 5100 and ranking[0].matches == 4)
	assert(MatchStats.for_hero(rows, "thor").size() == 4 and MatchStats.for_villain(rows, "ultron").size() == 3)
	assert(MatchStats.most_common(["a", "b", "b", ""]) == "b")
	# Rank: level costs grow, XP from wins, rescues, thugs and missions.
	var rank := MatchStats.rank(rows)
	assert(rank.xp == 4 * 100 + 35 + 5 * (4 * 2 + 5 * 2) + 3 * 10)
	assert(rank.level >= 2 and rank.into < rank.needed and not str(rank.name).is_empty())
	assert(MatchStats.rank([]).level == 1)
	# Achievements: tiers and progress; speed counts downwards.
	var awards := MatchStats.achievements(rows)
	var by := {}
	for a in awards:
		by[a.id] = a
	assert(by.wins.tier == 1 and by.wins.next == 10)
	assert(by.speed.tier == 3 and by.speed.next == -1 and by.speed.progress == 1.0)
	assert(by.matches.tier == 1 and by.villains.tier == 1)
	assert(by.duo.tier == 1 and by.squad.tier == 1)
	assert(MatchStats.next_goals(awards, 3).size() == 3)
	assert(MatchStats.next_goals(awards, 3).all(func(a: Dictionary) -> bool: return int(a.next) >= 0))
	assert(MatchStats.duration(1500) == "25 min" and MatchStats.duration(3900) == "1 h 05 min")
	assert(MatchStats.date("2026-12-17T20:15:00") == "17.12.2026 · 20:15" and MatchStats.clock(923) == "15:23")
	# End of match report: XP parts, level-ups, records and new tiers.
	var fresh: Dictionary = MatchStats.normalize([_row(true, ["iron_man", "thor"], "red_skull", 600, {"missions": 3, "rescued": 12, "thugs": 9})])[0]
	var report := MatchStats.match_report(rows, fresh)
	assert(report.xp == 100 + 12 * 2 + 9 * 2 + 30 and report.parts.size() == 4)
	assert(report.rank_after.xp == report.rank_before.xp + report.xp)
	var broken := {}
	for r in report.records:
		broken[r.title] = r.broken
	assert(broken["Meiste Rettungen"] and broken["Meiste Handlanger"] and broken["Schnellster Sieg"])
	assert(broken["Siegesserie"] and report.streak == 3 and not report.first_win)
	var loss: Dictionary = MatchStats.normalize([_row(false, ["hulk", "thor"], "kang", 3000, {"rescued": 0, "thugs": 0})])[0]
	var low := MatchStats.match_report(rows, loss)
	assert(low.xp == 35 and low.records.all(func(r: Dictionary) -> bool: return not r.broken) and not low.first_win)
	var first := MatchStats.match_report([], fresh)
	assert(first.first_win and first.tiers.any(func(a: Dictionary) -> bool: return a.title == "Siegertyp" and a.tier == 1))
	assert(first.rank_before.level == 1 and first.rank_after.xp == first.xp)
	# The screen builds every page with and without history.
	var db := ContentDB.new()
	db.load_all()
	for history in [[], [old, _row(false, ["hulk", "thor"], "ultron", 2000)]]:
		var screen: Control = Screen.new()
		root.add_child(screen)
		screen.setup(db, history)
		for page in Screen.TABS.size():
			screen.open_page(page)
			await process_frame
			assert(screen.page_index == page and screen._page.get_child_count() > 0)
		screen.open_page(1, "hulk")
		screen.open_page(2, "ultron")
		await process_frame
		screen.queue_free()
		await process_frame
	print("STATS_TEST_OK")
	quit()


func _initialize() -> void:
	_run.call_deferred()
