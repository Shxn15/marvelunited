extends CanvasLayer
## The TV mode: up to four phones play, and this PC is their TV. It listens for them
## (local_server.gd), shows them what they may do (controller_view.gd), lets the TV follow their
## thumbs (couch.gd) and has the window with the code (tv_panel.gd). Lives with ReleaseSession, so
## a rematch does not need another scan.

const Server := preload("res://scripts/tv/local_server.gd")
const View := preload("res://scripts/tv/controller_view.gd")
const Couch := preload("res://scripts/tv/couch.gd")
const TvPanel := preload("res://scripts/tv/tv_panel.gd")

var server := Server.new()
var view := View.new()
var couch := Couch.new()
var _panel: TvPanel
var _addresses := []
var _index := 0
var _with_us := 0


func _ready() -> void:
	layer = 100
	view.couch = couch
	view.code_wanted.connect(_on_code_wanted)
	view.phones.changed.connect(_on_phones)
	server.paired.connect(func() -> void: view.phones.keep(server.address(), true))
	_listen(false)
	_wake.call_deferred()


## Phones were here the last time and the TV mode was still on: they come back by themselves.
func _wake() -> void:
	if SecondWindow.is_this() or server.is_open() or not bool(view.phones.recall("on", false)) or view.phones.key().is_empty():
		return
	_addresses = Server.interfaces()
	_index = _addresses.find(str(view.phones.recall("address", "")))
	if _index >= 0 and server.open(_addresses[_index], view.phones, view.media.serve):
		_listen(true)


func _listen(on: bool) -> void:
	set_process(on)
	set_process_input(on)


func _process(delta: float) -> void:
	server.poll()
	for said: Array in view.phones.poll():
		view.hear(said[0], said[1])
	# Somebody has been away for too long, or nobody is left.
	var count := view.phones.with_us().size()
	if count != _with_us:
		_with_us = count
		view.phones.changed.emit()
	view.check_dialog()
	view.tell()
	couch.advance(delta, view.remote)


func _input(event: InputEvent) -> void:
	if event is InputEventMouseButton or (event is InputEventMouseMotion and event.relative.length() > 1.5):
		couch.touched()


func _exit_tree() -> void:
	server.stop()
	view.media.leave()


# ---------------------------------------------------------------- the window with the code

func show_panel() -> void:
	if is_instance_valid(_panel):
		return
	_addresses = Server.interfaces()
	if not server.is_open():
		_index = maxi(0, _addresses.find(str(view.phones.recall("address", ""))))
		_open()
	view.phones.show_code()
	_draw_panel()


func _open() -> void:
	server.stop()
	if not _addresses.is_empty() and server.open(_addresses[_index], view.phones, view.media.serve):
		_listen(true)


func _draw_panel() -> void:
	_drop_panel()
	_panel = TvPanel.new()
	add_child(_panel)
	_panel.setup(view.phones, server.url() if server.is_open() else "", _addresses.size())
	_panel.closed.connect(_close)
	_panel.stopped.connect(stop)
	_panel.renewed.connect(func() -> void:
		view.phones.forget()
		view.phones.show_code()
		_draw_panel())
	_panel.network_wanted.connect(func() -> void:
		_index = (_index + 1) % _addresses.size()
		_open()
		_draw_panel())
	view.code_shown = true
	view.invalidate()


func _drop_panel() -> void:
	if is_instance_valid(_panel):
		_panel.hide()
		_panel.queue_free()
	_panel = null


func _on_code_wanted(on: bool) -> void:
	if on:
		show_panel.call_deferred()
	else:
		_close()


func _on_phones() -> void:
	if is_instance_valid(_panel):
		_panel.refresh()


## The code is gone; whoever is there begins.
func _close() -> void:
	_drop_panel()
	view.phones.hide_code()
	view.code_shown = false
	for phone in view.phones.here():
		phone.ready = true
	view.invalidate()
	if view.phones.all.is_empty() and view.phones.key().is_empty():
		# Nobody ever came: there is nothing to listen for.
		_quiet()


## TV mode off. The phones may come back with their key once it is on again.
func stop() -> void:
	var address := server.address()
	if not address.is_empty() and not view.phones.key().is_empty():
		view.phones.keep(address, false)
	view.phones.leave()
	_drop_panel()
	view.code_shown = false
	_quiet()
	view.invalidate()


func _quiet() -> void:
	server.stop()
	_listen(false)
	_with_us = 0
	view.remote = false
	view.settle_villain()
	couch.advance(0.0, false)
