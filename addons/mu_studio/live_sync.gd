@tool
extends RefCounted
## Transport for the dedicated preview clone only. No shell, resets, pushes or stashes.
const BRANCH := "codex/live-test"
const ORIGIN := "https://github.com/Shxn15/marvelunited.git"
const INCOMING := "refs/mu-live/incoming"
const MARKER := ".git/mu-live-v1"

var root: String
var git: String
var origin: String


func _init(folder: String, executable: String, source: String = ORIGIN) -> void:
	root = normalize_path(folder)
	git = executable
	origin = source


# simplify_path alone leaves backslashes untouched in mixed Windows paths.
static func normalize_path(path: String) -> String:
	return path.replace("\\", "/").simplify_path().trim_suffix("/")


static func installation_problem(folder: String, local_app_data: String, platform: String) -> String:
	if platform != "Windows":
		return "Auto-Sync ist für Windows eingerichtet."
	if local_app_data.is_empty():
		return "Windows-Variable LOCALAPPDATA fehlt."
	var expected := normalize_path(local_app_data.path_join("MarvelUnited-Live/Projekt"))
	if normalize_path(folder).nocasecmp_to(expected) != 0:
		return "Falscher Projektordner. Erwartet: " + expected
	var marker := normalize_path(folder).path_join(MARKER)
	if not FileAccess.file_exists(marker):
		return "Installationsmarker fehlt: " + marker
	if FileAccess.get_file_as_string(marker).strip_edges() != BRANCH:
		return "Installationsmarker hat nicht den erwarteten Branch."
	return ""


static func windows_git() -> String:
	var local := normalize_path(OS.get_environment("LOCALAPPDATA"))
	var desktop := local.path_join("GitHubDesktop")
	var versions := DirAccess.get_directories_at(desktop) if DirAccess.dir_exists_absolute(desktop) else PackedStringArray()
	versions.reverse()
	for version in versions:
		var bundled := desktop.path_join(version).path_join("resources/app/git/cmd/git.exe")
		if version.begins_with("app-") and FileAccess.file_exists(bundled):
			return bundled
	for folder in [OS.get_environment("ProgramFiles"), local.path_join("Programs")]:
		var path: String = normalize_path(folder).path_join("Git/cmd/git.exe")
		if FileAccess.file_exists(path):
			return path
	return ""


func _run(args: Array) -> Dictionary:
	var lines := []
	var flags := ["-C", root, "-c", "credential.interactive=false", "-c", "http.lowSpeedLimit=100",
		"-c", "http.lowSpeedTime=20", "-c", "core.fsmonitor=false"]
	var code := OS.execute(git, PackedStringArray(flags + args), lines, true)
	return {"ok": code == 0, "out": "".join(lines).strip_edges()}


func _value(args: Array) -> String:
	var result := _run(args)
	return result.out if result.ok else ""


func _guard() -> String:
	var marker := root.path_join(MARKER)
	if git.is_empty() or not FileAccess.file_exists(marker) or FileAccess.get_file_as_string(marker).strip_edges() != BRANCH:
		return "Keine eingerichtete Testkopie oder Git fehlt."
	if _value(["rev-parse", "--show-prefix"]) != "" or _value(["rev-parse", "--is-inside-work-tree"]) != "true":
		return "Projektordner ist kein eigenes Git-Repository."
	if _value(["symbolic-ref", "-q", "HEAD"]) != "refs/heads/" + BRANCH:
		return "Falscher Branch. Erwartet wird " + BRANCH + "."
	if _value(["remote", "get-url", "--all", "origin"]) != origin:
		return "Die GitHub-Quelle stimmt nicht."
	for name in ["index.lock", "MERGE_HEAD", "CHERRY_PICK_HEAD", "REVERT_HEAD", "BISECT_START",
			"rebase-merge", "rebase-apply", "sequencer"]:
		var path := root.path_join(".git/" + name)
		if FileAccess.file_exists(path) or DirAccess.dir_exists_absolute(path):
			return "Git bearbeitet die Testkopie. Bitte Vorgang abschließen."
	return ""


func _clean() -> String:
	var state := _run(["status", "--porcelain=v1", "--untracked-files=all", "--ignore-submodules=none"])
	if not state.ok:
		return "Git-Status nicht lesbar."
	if not state.out.is_empty():
		return "Lokale Änderung geschützt · " + state.out.get_slice("\n", 0).left(92)
	return ""


# Called by the worker. Fetch only; never change the open project from this thread.
func poll() -> Dictionary:
	var problem := _guard()
	if not problem.is_empty():
		return {"stop": problem}
	var previous := _value(["rev-parse", "--verify", "HEAD"])
	if previous.is_empty():
		return {"stop": "Lokaler Commit fehlt."}
	var fetch := _run(["fetch", "--no-tags", "--no-recurse-submodules", "--no-write-fetch-head",
		origin, "refs/heads/" + BRANCH + ":" + INCOMING])
	if not fetch.ok:
		return {"retry": "Abruf fehlgeschlagen. Neuer Versuch in 10 s.", "detail": fetch.out.left(350)}
	var target := _value(["rev-parse", "--verify", INCOMING + "^{commit}"])
	if target.is_empty():
		return {"stop": "Keine eindeutige Version empfangen."}
	problem = _clean()
	if not problem.is_empty():
		return {"stop": problem}
	if previous != target and not _run(["merge-base", "--is-ancestor", previous, target]).ok:
		return {"stop": "Abweichende Historie oder eigene Commits. Kein automatischer Merge."}
	return {"previous": previous, "target": target}


# The editor holds its main thread for the local fast-forward only. Revalidate
# after the fetch, including edits made while the game was running.
func apply_update(change: Dictionary) -> Dictionary:
	var problem := _guard()
	if not problem.is_empty():
		return {"stop": problem}
	var target: String = change.target
	if _value(["rev-parse", "HEAD"]) != change.previous or _value(["rev-parse", INCOMING]) != target:
		return {"stop": "Git-Stand hat sich seit der Prüfung geändert."}
	problem = _clean()
	if not problem.is_empty():
		return {"stop": problem}
	var result := _run(["merge", "--ff-only", "--no-overwrite-ignore", "--no-edit", target])
	if not result.ok or _value(["rev-parse", "HEAD"]) != target:
		return {"stop": "Git hat die Aktualisierung angehalten. Details im Hinweis.", "detail": result.out.left(400)}
	var changed := _run(["diff", "--name-only", change.previous, target, "--", "project.godot", "addons/"])
	return {"head": target, "restart": not changed.ok or not changed.out.is_empty()}
