@tool
extends EditorPlugin
## Native Godot editor controls only. Never instantiated by an exported game.
const Sync := preload("res://addons/mu_studio/live_sync.gd")
const PROFILE := "res://design/studio.tres"
const LAB := "res://editor_previews/"
const PREVIEWS := {"Hauptmenü": "menu", "Helden": "heroes", "Schurken": "villains",
	"Tisch": "board", "Kartenflug": "card", "Schurkenkarte": "plan", "Angriff": "impact", "BAM!": "bam"}

var tuning := preload("res://addons/mu_studio/tuning.gd").new()
var panel: VBoxContainer
var tab: Button
var status: Label
var toggle: CheckButton
var manual: Button
var timer: Timer
var sync: Sync
var worker: Thread
var pending := {}
var blocked := false
var restart := false
var skip_result := false
var verify_startup := false


func _enter_tree() -> void:
	print("MU Studio · Editor bereit")
	verify_startup = OS.get_cmdline_user_args().has("--mu-sync-verify")
	panel = VBoxContainer.new()
	panel.name = "MUStudio"
	tab = add_control_to_bottom_panel(panel, "MU Studio")
	var top := HFlowContainer.new()
	panel.add_child(top)
	_button(top, "Design bearbeiten", _edit_profile)
	for caption: String in PREVIEWS:
		_button(top, "▶ " + caption, _preview.bind(PREVIEWS[caption]))
	tuning.build(panel)
	add_debugger_plugin(tuning)
	var row := HBoxContainer.new()
	panel.add_child(row)
	toggle = CheckButton.new()
	toggle.text = "Auto-Sync · 10 s"
	row.add_child(toggle)
	manual = _button(row, "Jetzt prüfen", _check)
	status = Label.new()
	status.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	status.clip_text = true
	row.add_child(status)
	timer = Timer.new()
	timer.wait_time = 10.0
	timer.timeout.connect(_check)
	add_child(timer)
	toggle.toggled.connect(_toggle)
	if OS.get_cmdline_user_args().has("--mu-project-save-verify"):
		# Allow the editor to finish opening before the explicit test save.
		toggle.disabled = true
		manual.disabled = true
		get_tree().create_timer(1.0).timeout.connect(_enable_live)
	else:
		_enable_live()


func _button(container: Container, caption: String, action: Callable) -> Button:
	var button := Button.new()
	button.text = caption
	button.pressed.connect(action)
	container.add_child(button)
	return button


func _edit_profile() -> void:
	# Editing shared settings is explicit. Pause before the first unsaved inspector edit.
	if toggle.button_pressed:
		toggle.button_pressed = false
	EditorInterface.edit_resource(load(PROFILE))


func _preview(key: String) -> void:
	if EditorInterface.is_playing_scene():
		_message("Erst die laufende Vorschau mit F8 beenden.")
		return
	EditorInterface.play_custom_scene(LAB + key + ".tscn")


func _enable_live() -> void:
	toggle.disabled = true
	manual.disabled = true
	set_process(false)
	# CI explicitly asks the editor to exercise the same serializer as Project Settings.
	# In ordinary sessions this never writes project.godot.
	if OS.get_cmdline_user_args().has("--mu-project-save-verify"):
		if EditorInterface.get_resource_filesystem().is_scanning():
			get_tree().create_timer(0.25).timeout.connect(_enable_live)
			return
		var ok := _verify_project_save()
		if not ok or not verify_startup:
			get_tree().quit.call_deferred(0 if ok else 1)
			return
	var root := Sync.normalize_path(ProjectSettings.globalize_path("res://"))
	var problem := Sync.installation_problem(root, OS.get_environment("LOCALAPPDATA"), OS.get_name())
	if not problem.is_empty():
		_message("Lokales Studio · " + problem, "Geöffnet: " + root)
		_finish_verify(false)
		return
	var git := Sync.windows_git()
	if git.is_empty():
		_message("Git fehlt. GitHub Desktop installieren und Godot neu starten.")
		_finish_verify(false)
		return
	sync = Sync.new(root, git)
	toggle.disabled = false
	manual.disabled = false
	toggle.button_pressed = true


func _verify_project_save() -> bool:
	var path := ProjectSettings.globalize_path("res://project.godot")
	var before := FileAccess.get_file_as_bytes(path)
	if before.is_empty() or ProjectSettings.save() != OK:
		printerr("MU_PROJECT_SAVE_FAILED · project.godot nicht lesbar oder speicherbar")
		return false
	if FileAccess.get_file_as_bytes(path) != before:
		printerr("MU_PROJECT_SAVE_FAILED · Godot hat project.godot umgeschrieben")
		return false
	print("MU_PROJECT_SAVE_OK · project.godot byte-identisch · " + DisplayServer.get_name())
	return true


func _toggle(active: bool) -> void:
	if active:
		timer.start()
		_check()
	else:
		timer.stop()
		pending.clear()
		skip_result = worker != null
		_message("Pausiert · keine automatischen Änderungen")


func _check() -> void:
	if worker != null or not pending.is_empty() or restart or sync == null:
		return
	blocked = false
	manual.disabled = true
	worker = Thread.new()
	if worker.start(sync.poll) != OK:
		worker = null
		_stop("Hintergrundprüfung konnte nicht starten.")
		return
	set_process(true)
	if status.text.is_empty() or not toggle.button_pressed:
		_message("Prüfe GitHub …")


func _process(_delta: float) -> void:
	if worker != null:
		if worker.is_alive():
			return
		var result: Dictionary = worker.wait_to_finish()
		worker = null
		manual.disabled = false
		if skip_result:
			skip_result = false
		elif result.has("stop"):
			_stop(result.stop, result.get("detail", ""))
		elif result.has("retry"):
			_message(result.retry if toggle.button_pressed else "Abruf fehlgeschlagen.", result.detail)
			_finish_verify(false)
		elif result.previous == result.target:
			_message("Aktuell · " + result.target.left(8) + " · " + Time.get_time_string_from_system())
			_finish_verify(toggle.button_pressed and not toggle.disabled and not timer.is_stopped())
		else:
			pending = result
			# Verification uses a freshly updated clone and must not change its files.
			_finish_verify(false)
			if verify_startup:
				pending.clear()
	if pending.is_empty():
		set_process(false)
		return
	if EditorInterface.is_playing_scene():
		_message("Update bereit · nach F8 wird es übernommen.")
		tab.text = "MU Studio · Update"
		return
	if EditorInterface.get_resource_filesystem().is_scanning():
		_message("Warte auf Godots Dateiimport …")
		return
	if not EditorInterface.get_unsaved_scenes().is_empty() or not EditorInterface.get_script_editor().get_unsaved_files().is_empty():
		_stop("Ungespeicherte Szene oder Skript geschützt.")
		return
	var applied := sync.apply_update(pending)
	pending = {}
	set_process(false)
	if applied.has("stop"):
		_stop(applied.stop, applied.get("detail", ""))
		return
	restart = applied.restart
	if restart:
		timer.stop()
		toggle.disabled = true
		toggle.set_pressed_no_signal(false)
		manual.disabled = true
		_message("Studio oder Projekt geändert · Projekt bitte neu öffnen.")
		tab.text = "MU Studio · Neustart"
	else:
		_message("Aktualisiert · " + applied.head.left(8) + " · nach dem Import mit F5 testen.")
		tab.text = "MU Studio · Neu"
	EditorInterface.get_resource_filesystem().scan()


func _stop(reason: String, detail: String = "") -> void:
	timer.stop()
	toggle.set_pressed_no_signal(false)
	manual.disabled = false
	pending.clear()
	blocked = true
	_message("Angehalten · " + reason, detail)
	tab.text = "MU Studio · Stopp"
	_finish_verify(false)


# Explicit CI-only startup check: exercise the real editor, timer and Git worker.
func _finish_verify(success: bool) -> void:
	if not verify_startup:
		return
	if success:
		print("MU_AUTO_SYNC_OK " + status.text)
	else:
		printerr("MU_AUTO_SYNC_FAILED " + status.tooltip_text)
	get_tree().quit.call_deferred(0 if success else 1)


func _message(message: String, detail: String = "") -> void:
	status.text = message
	status.tooltip_text = message + "\n" + detail
	tab.tooltip_text = status.tooltip_text
	if not restart and not blocked:
		tab.text = "MU Studio" if toggle.button_pressed else "MU Studio · Lokal"


func _exit_tree() -> void:
	remove_debugger_plugin(tuning)
	timer.stop()
	if worker != null:
		worker.wait_to_finish()
	timer.queue_free()
	remove_control_from_bottom_panel(panel)
	panel.queue_free()
