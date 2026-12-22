extends SceneTree
## BamHits: the heroes the view throws back in the BAM! blow. Plays seeded paced bot games
## with every villain and compares the forecast at each BAM! with the damage that follows.
## Nobody may be thrown back who is not hit; and unless the players or a protection decide
## who is hit, everybody who is hit must be known from the start.

const Bot := preload("res://tests/bot.gd")
const MAX_STEPS := 900

var g: GameController
var _cue := {}
## The BAM! whose effects are resolving: forecast and actual hits.
var _sure: Array = []
var _hit: Array = []
var _asked := false
var _open := false
var _bams := 0
var _known := 0
var _late := {}


func _init() -> void:
	var db := ContentDB.new()
	db.load_all()
	var original: Dictionary = db.scenario.duplicate(true)
	var villains: Array = db.villains.keys()
	villains.sort()
	var heroes: Array = db.heroes.keys()
	heroes.sort()
	var cursor := 0
	for index in villains.size():
		for run in 5:
			db.scenario = original.duplicate(true)
			db.scenario.villain = villains[index]
			var team: Array = []
			for i in 3 if run % 2 == 0 else 4:
				team.append(heroes[(cursor + i * 7) % heroes.size()])
			cursor += 11
			db.scenario.heroes = team
			_play(db, 4100 + index * 10 + run)
	print("BAMs %d, heroes known at once %d, later (decision or protection) %s" % [_bams, _known, _late])
	assert(_bams > 500 and _known > 400)
	print("BAM_HITS_OK")
	quit(0)


func _play(db: ContentDB, seed_value: int) -> void:
	g = GameController.new()
	g.paced = true
	g.presentation.connect(func(e: Dictionary) -> void: _cue = e)
	_open = false
	g.setup(db, seed_value)
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value
	for step in MAX_STEPS:
		if g.game_over:
			break
		if g.waiting:
			_watch(_cue)
			g.resume_presentation()
		elif not g.pending.is_empty():
			_asked = true
			g.resolve_choice(rng.randi_range(0, g.pending.options.size() - 1))
		else:
			g.perform(Bot.choose(g, g.get_actions(), rng))
	g.abandon()


## Sees every cue as the view does: after the step that sent it, before the next one.
func _watch(e: Dictionary) -> void:
	if e.kind == "bam" and g.villain.in_play and not g.game_over:
		_bams += 1
		_open = true
		_asked = false
		_hit.clear()
		_sure = BamHits.sure(g, e)
		_known += _sure.size()
		# Runs when the effects of this BAM! and everything they queued are done.
		var own: Array = g.villain.bam_effects
		if e.has("inherited"):
			own = g.villain.behaviour.inherited_bams(g).filter(func(b: Dictionary) -> bool: return b.name == e.inherited)[0].effects
		g._queue.insert(own.size(), _compare.bind(g.villain.id))
	elif e.kind == "damage" and e.actor is HeroState and _open and e.actor not in _hit:
		_hit.append(e.actor)
	elif e.kind == "six_bam":
		_bams += 1
		for h: HeroState in BamHits.sure(g, e):
			_known += 1
			assert(h.location in e.targets, "%s is not where %s strikes" % [h.name, e.id])


func _compare(id: String) -> void:
	_open = false
	for h: HeroState in _sure:
		assert(h in _hit or h.ko, "%s: %s would be thrown back without a hit" % [id, h.name])
	for h: HeroState in _hit:
		if h not in _sure:
			_late[id] = int(_late.get(id, 0)) + 1
			assert(_asked or _protected(h), "%s: %s is hit, but BamHits did not know" % [id, h.name])


func _protected(h: HeroState) -> bool:
	return not h.guards.is_empty() or BamHits._may_avoid(g, h)
