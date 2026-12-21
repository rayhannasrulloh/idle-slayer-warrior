extends Node
## Offline-first local save manager (Autoload `SaveManager`).
## Maps `user://save.json` to IndexedDB on Web and app storage on Android.
## Falls back cleanly to defaults when missing or corrupt; supports explicit paths for tests.

const DEFAULT_SAVE_PATH: String = "user://save.json"
const AUTOSAVE_INTERVAL: float = 10.0

var state: GameState = GameState.create_default()
var mode_label: String = "LOCAL_ONLY"
var _autosave_accum: float = 0.0


func _ready() -> void:
	mode_label = "CLOUD" if AppConfig.is_cloud_enabled() else "LOCAL_ONLY"
	load_game()


func _process(delta: float) -> void:
	_autosave_accum += delta
	if _autosave_accum >= AUTOSAVE_INTERVAL:
		_autosave_accum = 0.0
		save_game()


func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_CLOSE_REQUEST or what == NOTIFICATION_APPLICATION_PAUSED:
		save_game()


func save_game(path: String = DEFAULT_SAVE_PATH) -> bool:
	var ok: bool = save_to_path(state, path)
	if ok:
		EventBus.save_completed.emit()
	return ok


func load_game(path: String = DEFAULT_SAVE_PATH) -> bool:
	var ok: bool = load_from_path(state, path)
	if not ok:
		state.reset()
	return ok


static func save_to_path(target_state: GameState, path: String = DEFAULT_SAVE_PATH) -> bool:
	var json_text: String = JSON.stringify(target_state.to_dict(), "\t")
	var tmp_path: String = path + ".tmp"
	var fh: FileAccess = FileAccess.open(tmp_path, FileAccess.WRITE)
	if fh == null:
		fh = FileAccess.open(path, FileAccess.WRITE)
		if fh == null:
			push_warning("SaveManager: failed to open %s for write" % path)
			return false
		fh.store_string(json_text)
		fh.flush()
		return true

	fh.store_string(json_text)
	fh.flush()
	fh = null

	var abs_tmp: String = ProjectSettings.globalize_path(tmp_path)
	var abs_dst: String = ProjectSettings.globalize_path(path)
	var err: Error = DirAccess.rename_absolute(abs_tmp, abs_dst)
	if err != OK:
		# Fallback if destination overwrite rename fails on platform FS.
		var direct: FileAccess = FileAccess.open(path, FileAccess.WRITE)
		if direct == null:
			return false
		direct.store_string(json_text)
		direct.flush()
		if FileAccess.file_exists(tmp_path):
			DirAccess.remove_absolute(abs_tmp)
	return true


static func load_from_path(target_state: GameState, path: String = DEFAULT_SAVE_PATH) -> bool:
	if not FileAccess.file_exists(path):
		return false
	var text: String = FileAccess.get_file_as_string(path)
	if text.strip_edges().is_empty():
		return false
	var parser := JSON.new()
	if parser.parse(text) != OK:
		push_warning("SaveManager: corrupt JSON in %s, using defaults" % path)
		return false
	if not (parser.data is Dictionary):
		return false
	target_state.apply_dict(parser.data)
	return true
