class_name PerformanceTrace
extends RefCounted
## Lightweight local measurements. Zero memory monitors are unavailable on
## some release builds/headless renderers, not evidence of zero memory use.
const PATH := "user://performance.jsonl"
static var _started := false

static func record(stage: String, elapsed_ms: int, details: Dictionary = {}) -> void:
	var row := details.duplicate()
	row["stage"] = stage
	row["elapsed_ms"] = elapsed_ms
	row["engine_uptime_ms"] = Time.get_ticks_msec()
	row["timestamp"] = Time.get_datetime_string_from_system()
	row["renderer"] = DisplayServer.get_name()
	row["static_memory_bytes"] = _available(Performance.MEMORY_STATIC)
	row["video_memory_bytes"] = _available(Performance.RENDER_VIDEO_MEM_USED)
	row["texture_memory_bytes"] = _available(Performance.RENDER_TEXTURE_MEM_USED)
	row["fps"] = null if DisplayServer.get_name() == "headless" else _available(Performance.TIME_FPS)
	row["process_time_ms"] = Performance.get_monitor(Performance.TIME_PROCESS) * 1000.0
	row["resource_count"] = int(Performance.get_monitor(Performance.OBJECT_RESOURCE_COUNT))
	var line := JSON.stringify(row)
	print("PERF ", line)
	if DisplayServer.get_name() == "headless":
		return
	var file: FileAccess
	if not _started:
		_started = true
		file = FileAccess.open(PATH, FileAccess.WRITE)
	else:
		file = FileAccess.open(PATH, FileAccess.READ_WRITE)
	if file != null:
		file.seek_end()
		file.store_line(line)
		file.close()

static func _available(monitor: int) -> Variant:
	var value := int(Performance.get_monitor(monitor))
	return value if value > 0 else null
