class_name MatchStats
extends RefCounted
## Everything the statistics screen shows, computed from MatchHistory rows:
## totals, per hero and villain profiles, streaks, records, agent rank (XP) and
## achievements with three tiers each. No rendering; older rows without the newer
## fields count as 0 there.

const RANKS := ["Rekrut", "Agent", "Spezialagent", "Feldagent", "Elite-Agent", "Held", "Avenger", "Legende"]
## Achievements: value is a key of totals(); "below" means smaller is better.
const ACHIEVEMENTS := [
	{"id": "wins", "title": "Siegertyp", "text": "Gewinne Partien", "icon": "trophy", "value": "wins", "targets": [1, 10, 50]},
	{"id": "matches", "title": "Dauerbrenner", "text": "Spiele Partien", "icon": "matches", "value": "matches", "targets": [5, 25, 100]},
	{"id": "streak", "title": "Unaufhaltsam", "text": "Gewinne Partien in Folge", "icon": "streak", "value": "best_streak", "targets": [3, 5, 10]},
	{"id": "rescued", "title": "Retter der Stadt", "text": "Rette Zivilisten", "icon": "civilian", "value": "rescued", "targets": [25, 150, 500]},
	{"id": "thugs", "title": "Aufräumkommando", "text": "Besiege Handlanger", "icon": "thug", "value": "thugs", "targets": [25, 150, 500]},
	{"id": "missions", "title": "Auftrag erfüllt", "text": "Erfülle Missionen", "icon": "mission", "value": "missions", "targets": [10, 50, 150]},
	{"id": "villains", "title": "Schurkenjäger", "text": "Besiege verschiedene Schurken", "icon": "skull", "value": "villains_beaten", "targets": [3, 10, 20]},
	{"id": "heroes", "title": "Große Besetzung", "text": "Spiele verschiedene Helden", "icon": "hero", "value": "heroes_played", "targets": [5, 15, 30]},
	{"id": "speed", "title": "Blitzeinsatz", "text": "Gewinne schneller als", "icon": "speed", "value": "fastest_win", "targets": [1800, 1200, 900], "below": true},
	{"id": "duo", "title": "Dynamisches Duo", "text": "Gewinne zu zweit", "icon": "team", "value": "duo_wins", "targets": [1, 10, 25]},
	{"id": "squad", "title": "Volle Truppe", "text": "Gewinne mit vier Helden", "icon": "team", "value": "squad_wins", "targets": [1, 5, 15]},
	{"id": "time", "title": "Im Einsatz", "text": "Spielzeit in Stunden", "icon": "clock", "value": "hours", "targets": [1, 10, 50]},
]


## Fills in defaults so older rows work everywhere.
static func normalize(rows: Array) -> Array:
	var result: Array = []
	for r in rows:
		if not r is Dictionary:
			continue
		var heroes: Array = r.get("heroes", [])
		result.append({
			"id": str(r.get("id", "")), "date": str(r.get("date", "")), "heroes": heroes,
			"villain": str(r.get("villain", "")), "locations": r.get("locations", []),
			"scored": bool(r.get("scored", false)), "points": int(r.get("points", 0)),
			"won": bool(r.get("won", false)), "seconds": int(r.get("seconds", 0)),
			"thugs": int(r.get("thugs", 0)), "rescued": int(r.get("rescued", 0)),
			"missions": int(r.get("missions", 0)), "reason": str(r.get("reason", "")),
			"villain_hp": int(r.get("villain_hp", -1)), "villain_max": int(r.get("villain_max", -1)),
			"team": int(r.get("team", heroes.size())),
			"replay": r.get("replay", {}) if r.get("replay", {}) is Dictionary else {},
		})
	return result


static func totals(rows: Array) -> Dictionary:
	var t := {"matches": rows.size(), "scored": 0, "wins": 0, "losses": 0, "seconds": 0, "rescued": 0, "thugs": 0,
		"missions": 0, "fastest_win": 0, "duo_wins": 0, "squad_wins": 0, "best_rescued": 0, "best_thugs": 0}
	var villains := {}
	var heroes := {}
	for r in rows:
		t.seconds += r.seconds
		t.rescued += r.rescued
		t.thugs += r.thugs
		t.missions += r.missions
		t.best_rescued = maxi(t.best_rescued, r.rescued)
		t.best_thugs = maxi(t.best_thugs, r.thugs)
		for h in r.heroes:
			heroes[h] = true
		if r.get("scored", false):
			t.scored += 1
			continue
		if r.won:
			t.wins += 1
			villains[r.villain] = true
			if r.seconds > 0 and (t.fastest_win == 0 or r.seconds < t.fastest_win):
				t.fastest_win = r.seconds
			if r.team == 2:
				t.duo_wins += 1
			if r.team >= 4:
				t.squad_wins += 1
	t.losses = t.matches - t.wins - t.scored
	t.rate = 100.0 * t.wins / maxi(1, t.matches - t.scored)
	t.villains_beaten = villains.size()
	t.heroes_played = heroes.size()
	t.hours = int(t.seconds / 3600.0)
	t.avg_seconds = int(t.seconds / float(maxi(1, t.matches)))
	var s := streaks(rows)
	t.best_streak = s.best
	t.current_streak = s.current
	return t


## Win streaks in the order the rows were played.
static func streaks(rows: Array) -> Dictionary:
	var best := 0
	var run := 0
	for r in rows:
		if r.get("scored", false):
			continue
		run = run + 1 if r.won else 0
		best = maxi(best, run)
	return {"best": best, "current": run}


static func for_hero(rows: Array, id: String) -> Array:
	return rows.filter(func(r: Dictionary) -> bool: return id in r.heroes)


static func for_villain(rows: Array, id: String) -> Array:
	return rows.filter(func(r: Dictionary) -> bool: return r.villain == id)


## Heroes by time played: [{"id", "seconds", "matches", "wins"}], most played first.
static func hero_ranking(rows: Array) -> Array:
	var by := {}
	for r in rows:
		for h in r.heroes:
			var e: Dictionary = by.get(h, {"id": h, "seconds": 0, "matches": 0, "wins": 0})
			e.seconds += r.seconds
			e.matches += 1
			e.wins += 1 if r.won else 0
			by[h] = e
	var list: Array = by.values()
	list.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		return a.seconds > b.seconds if a.seconds != b.seconds else a.matches > b.matches)
	return list


## Most frequent value of `key` among `rows`, or "" when there is none.
static func most_common(values: Array) -> String:
	var counts := {}
	var best := ""
	for v in values:
		var k := str(v)
		if k.is_empty():
			continue
		counts[k] = int(counts.get(k, 0)) + 1
		if best.is_empty() or counts[k] > counts[best]:
			best = k
	return best


# ---------------------------------------------------------------- rank

static func xp_for(r: Dictionary) -> int:
	return (100 if r.won else 35) + r.rescued * 2 + r.thugs * 2 + r.missions * 10


static func level_cost(level: int) -> int:
	return 150 + 75 * level


## {"level", "name", "xp", "into", "needed"}: level starts at 1.
static func rank(rows: Array) -> Dictionary:
	var xp := 0
	for r in rows:
		xp += xp_for(r)
	var level := 1
	var left := xp
	while left >= level_cost(level):
		left -= level_cost(level)
		level += 1
	var name: String = RANKS[mini(int((level - 1) / 3.0), RANKS.size() - 1)]
	return {"level": level, "name": name, "xp": xp, "into": left, "needed": level_cost(level)}


# ---------------------------------------------------------------- achievements

## [{..definition, "value", "tier" (0-3), "next" (target or -1), "progress" 0..1}]
static func achievements(rows: Array) -> Array:
	var t := totals(rows)
	var result: Array = []
	for a in ACHIEVEMENTS:
		var entry: Dictionary = a.duplicate(true)
		var value := int(t.get(a.value, 0))
		var below := bool(a.get("below", false))
		var tier := 0
		for target in a.targets:
			var reached := value > 0 and value <= int(target) if below else value >= int(target)
			if reached:
				tier += 1
		entry.value = value
		entry.tier = tier
		entry.next = int(a.targets[tier]) if tier < a.targets.size() else -1
		if entry.next < 0:
			entry.progress = 1.0
		elif below:
			entry.progress = 0.0 if value <= 0 else clampf(float(entry.next) / float(value), 0.0, 0.99)
		else:
			var floor_value := int(a.targets[tier - 1]) if tier > 0 else 0
			entry.progress = clampf(float(value - floor_value) / float(maxi(1, entry.next - floor_value)), 0.0, 0.99)
		result.append(entry)
	return result


static func tier_count(list: Array) -> int:
	var n := 0
	for a in list:
		n += int(a.tier)
	return n


## Up to `count` achievements closest to their next tier.
static func next_goals(list: Array, count := 3) -> Array:
	var open := list.filter(func(a: Dictionary) -> bool: return int(a.next) >= 0)
	open.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return float(a.progress) > float(b.progress))
	return open.slice(0, count)


static func target_text(a: Dictionary, target: int) -> String:
	if a.id == "speed":
		return "%s %d min" % [a.text, int(target / 60.0)]
	return "%s: %d" % [a.text, target]


static func value_text(a: Dictionary) -> String:
	if a.id == "speed":
		return "—" if int(a.value) <= 0 else clock(int(a.value))
	return str(a.value)


## Minutes and seconds, e.g. "15:23".
static func clock(seconds: int) -> String:
	return "%d:%02d" % [int(seconds / 60.0), seconds % 60]


# ---------------------------------------------------------------- formatting

static func duration(seconds: int) -> String:
	var minutes := int(seconds / 60.0)
	if minutes < 60:
		return "%d min" % minutes
	return "%d h %02d min" % [int(minutes / 60.0), minutes % 60]


static func hours(seconds: int) -> String:
	return "%.1f h" % (seconds / 3600.0) if seconds >= 3600 else "%d min" % int(seconds / 60.0)


## "2026-12-17T20:15:00" -> "17.12.2026 · 20:15"
static func date(iso: String) -> String:
	var parts := iso.split("T")
	var d := parts[0].split("-")
	if d.size() != 3:
		return iso
	var time := parts[1].substr(0, 5) if parts.size() > 1 else ""
	return "%s.%s.%s%s" % [d[2], d[1], d[0], (" · " + time) if not time.is_empty() else ""]


static func percent(value: float) -> String:
	return "%d %%" % roundi(value)


# ---------------------------------------------------------------- end of match

## What one finished match changed: XP parts, rank before and after, records and
## achievement tiers. `before` are the normalized rows before it, `row` the
## normalized row of the match itself.
static func match_report(before: Array, row: Dictionary) -> Dictionary:
	var after := before.duplicate()
	after.append(row)
	var old := totals(before)
	var new := totals(after)
	var parts: Array = [
		{"title": "Sieg" if row.won else "Einsatz", "xp": 100 if row.won else 35},
		{"title": "%d Zivilisten gerettet" % row.rescued, "xp": row.rescued * 2},
		{"title": "%d Handlanger besiegt" % row.thugs, "xp": row.thugs * 2},
		{"title": "%d Missionen erfüllt" % row.missions, "xp": row.missions * 10},
	]
	var records: Array = [
		_record("Meiste Rettungen", row.rescued, old.best_rescued, str(row.rescued), str(old.best_rescued), row.rescued > old.best_rescued),
		_record("Meiste Handlanger", row.thugs, old.best_thugs, str(row.thugs), str(old.best_thugs), row.thugs > old.best_thugs),
	]
	var fastest_before: int = int(old.fastest_win)
	records.append(_record("Schnellster Sieg", row.seconds, fastest_before, clock(row.seconds) if row.won else "—",
		clock(fastest_before) if fastest_before > 0 else "—",
		row.won and row.seconds > 0 and (fastest_before == 0 or row.seconds < fastest_before)))
	records.append(_record("Siegesserie", int(new.current_streak), int(old.best_streak), str(new.current_streak),
		str(old.best_streak), row.won and int(new.current_streak) > int(old.best_streak)))
	var tiers: Array = []
	var old_awards := achievements(before)
	var new_awards := achievements(after)
	for i in new_awards.size():
		if int(new_awards[i].tier) > int(old_awards[i].tier):
			tiers.append({"title": new_awards[i].title, "tier": int(new_awards[i].tier), "icon": new_awards[i].icon})
	var first_win: bool = row.won and not before.any(func(r: Dictionary) -> bool: return r.won and r.villain == row.villain)
	return {"xp": xp_for(row), "parts": parts, "rank_before": rank(before), "rank_after": rank(after),
		"records": records, "tiers": tiers, "first_win": first_win, "matches": after.size(),
		"streak": int(new.current_streak), "rate": float(new.rate)}


static func _record(title: String, value: int, best: int, value_text: String, best_text: String, broken: bool) -> Dictionary:
	return {"title": title, "value": value, "best": best, "text": value_text, "best_text": best_text, "broken": broken and value > 0}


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
