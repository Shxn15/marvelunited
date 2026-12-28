class_name GhostHand
extends Node
## Plays decisions on the real table for somebody who does not sit at it: the bot (BotDriver) or a
## player at another screen (OnlineTable). A decision is {"action": {...}} or {"choice": 2}, as in
## the journal. point_out() shows it the way a pointer would: the card rises, the symbol slides
## out, the target lights up. play_out() then goes the same way as a click.

static var studio_profile := preload("res://design/studio.tres")

var _game: GameController
var _hud: Hud
var _playback: BoardPlayback


func setup(game: GameController, hud: Hud, playback: BoardPlayback) -> void:
	_game = game
	_hud = hud
	_playback = playback


## Nothing on the table moves any more, and nothing is on its way.
func at_rest() -> bool:
	return not (_game.flow_open or _playback.running or _playback.lanes.busy() or is_instance_valid(_playback.opening) \
		or _hud.laying_out or _hud.banner.busy() or _hud.hand_swoosh.busy() or _hud.hand_view.dealing() \
		or _hud.flights.busy() or _hud.exchange.moving())


## Where a player would have the pointer now.
func point_out(idea: Dictionary) -> void:
	if idea.has("choice"):
		var option: int = idea.choice
		if _card_of(option) >= 0:
			_hud.hand_view.present(_card_of(option))
		elif _hud.choice_stage.open:
			_hud.choice_stage.point(option)
		elif _hud.commander_view != null and _hud.commander_view.present(_hud.game):
			_hud.commander_view.point(option)
		elif _hud.crisis_stage.open:
			_hud.crisis_stage.point(option)
		elif _hud.exchange.visible:
			_hud.exchange.point(option)
		elif _hud.decision.visible:
			_hud.decision.point(option)
		elif option < _hud._actions_box.get_child_count():
			HudSkin.light(_hud._actions_box.get_child(option))
	elif idea.action.kind == "play":
		_hud.hand_view.present(idea.action.index)
	else:
		_hud.dock.point(idea.action)


## False when the rules do not allow it. Two cards that change places answer only once they lie
## there (StoryExchange.moving()).
func play_out(idea: Dictionary) -> bool:
	var question := _game.pending
	var entries := _game.journal.size()
	_game.unlocked(_do.bind(idea))
	return _game.journal.size() != entries or not is_same(question, _game.pending) or _hud.exchange.moving()


func _do(idea: Dictionary) -> void:
	if idea.has("choice"):
		if _card_of(idea.choice) >= 0:
			_hud._discard_index(_card_of(idea.choice))
		else:
			_hud.choose_option(idea.choice)
	elif idea.action.kind == "play":
		_hud._play_index(idea.action.index)
	else:
		_game.perform(idea.action)


## The card in the hand that this answer means, -1 if it is not about one.
func _card_of(option: int) -> int:
	return int(_game.pending.options[option].get("card_index", -1)) if _game.pending.kind in ["discard", "hand"] else -1
