extends Node
## Offline-first local save manager (Autoload `SaveManager`).
## Maps `user://save.json` to IndexedDB on Web and app storage on Android.
## Falls back cleanly to defaults when missing or corrupt; supports explicit paths for tests.

const DEFAULT_SAVE_PATH: String = "user://save.json"
const AUTOSAVE_INTERVAL: float = 10.0
const IMMEDIATE_SYNC_REASONS: PackedStringArray = ["boss_clear", "promotion", "summon", "combine", "offline_claim", "daily_claim", "ascend", "ember", "rift", "bestiary", "pause", "close", "manual"]

var state: GameState = GameState.create_default()
var mode_label: String = "LOCAL_ONLY"
var had_local_save: bool = false
var pending_offline_seconds: int = 0
var _autosave_accum: float = 0.0
var _force_remote_next: bool = false


func _ready() -> void:
	mode_label = "CLOUD" if AppConfig.is_cloud_enabled() else "LOCAL_ONLY"
	had_local_save = load_game()
	DailySystem.ensure_day(state, DailySystem.now_unix())
	if had_local_save:
		var ref_ts: int = maxi(state.last_save_unix, state.last_offline_claim_unix)
		if ref_ts > 0:
			pending_offline_seconds = maxi(0, int(Time.get_unix_time_from_system()) - ref_ts)
	if AppConfig.is_cloud_enabled():
		call_deferred("_bind_cloud")


func _bind_cloud() -> void:
	var cloud: Node = get_node_or_null("/root/SupabaseClient")
	if cloud == null or not bool(cloud.call("is_enabled")):
		return
	cloud.call("set_remote_save_callback", _on_remote_save_loaded)
	cloud.call("pull_save")


func _on_remote_save_loaded(remote_dict: Dictionary) -> void:
	var cloud: Node = get_node_or_null("/root/SupabaseClient")
	var winner: String = "local"
	if cloud != null:
		# to_dict() stamps last_save_unix with "now", so compare against the timestamp
		# of the last real local write instead; otherwise local would always win.
		var local_dict: Dictionary = state.to_dict()
		local_dict["last_save_unix"] = state.last_save_unix
		winner = str(cloud.call("choose_newer_save", local_dict, remote_dict, had_local_save))
	if _force_remote_next:
		# Explicit sign-in on this device: the account's save replaces local progress.
		# An account with no save yet adopts this device's progress instead.
		_force_remote_next = false
		winner = "remote" if not remote_dict.is_empty() else "local"
		if winner == "local":
			save_game(DEFAULT_SAVE_PATH, "manual")
	if winner == "remote":
		state.apply_dict(remote_dict)
		DailySystem.ensure_day(state, DailySystem.now_unix())
		save_to_path(state, DEFAULT_SAVE_PATH)
		had_local_save = true
		EventBus.currency_changed.emit()
		EventBus.stats_changed.emit()
		EventBus.equipment_changed.emit()
		EventBus.skills_changed.emit()
		EventBus.quests_changed.emit()
		EventBus.state_reloaded.emit()
		EventBus.toast_message.emit("Cloud save synced!")


## After "Sign in on another device": pull the account's cloud save and use it.
func load_account_save() -> void:
	var cloud: Node = get_node_or_null("/root/SupabaseClient")
	if cloud == null or not bool(cloud.call("is_enabled")):
		return
	_force_remote_next = true
	cloud.call("pull_save")


func _process(delta: float) -> void:
	_autosave_accum += delta
	if _autosave_accum >= AUTOSAVE_INTERVAL:
		_autosave_accum = 0.0
		if DailySystem.ensure_day(state, DailySystem.now_unix()):
			EventBus.quests_changed.emit()
		save_game(DEFAULT_SAVE_PATH, "auto")


func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_CLOSE_REQUEST:
		save_game(DEFAULT_SAVE_PATH, "close")
	elif what == NOTIFICATION_APPLICATION_PAUSED:
		save_game(DEFAULT_SAVE_PATH, "pause")


func save_game(path: String = DEFAULT_SAVE_PATH, reason: String = "auto") -> bool:
	var ok: bool = save_to_path(state, path)
	if ok:
		if path == DEFAULT_SAVE_PATH:
			state.last_save_unix = int(Time.get_unix_time_from_system())
			had_local_save = true
			_notify_cloud_dirty(reason)
		EventBus.save_completed.emit()
	return ok


func sync_cloud_now() -> bool:
	var cloud: Node = get_node_or_null("/root/SupabaseClient")
	if cloud == null or not bool(cloud.call("is_enabled")):
		return false
	if save_to_path(state, DEFAULT_SAVE_PATH):
		state.last_save_unix = int(Time.get_unix_time_from_system())
	had_local_save = true
	cloud.call("sync_now", state.to_dict(), {
		"max_stage_reached": maxi(1, state.max_stage_reached),
		"level": maxi(1, state.level),
		"bosses_defeated": maxi(0, state.bosses_defeated),
	})
	return true


func _notify_cloud_dirty(reason: String) -> void:
	var cloud: Node = get_node_or_null("/root/SupabaseClient")
	if cloud == null or not bool(cloud.call("is_enabled")):
		return
	var immediate: bool = IMMEDIATE_SYNC_REASONS.has(reason)
	cloud.call("mark_dirty", reason, immediate)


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
