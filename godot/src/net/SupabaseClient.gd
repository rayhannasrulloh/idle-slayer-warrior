extends Node
## Optional Supabase REST/Auth client (Autoload `SupabaseClient`).
## Uses Godot's built-in HTTPRequest so it runs on Desktop, Single-Thread Web, and Android.
## Falls back silently to LOCAL_ONLY mode when SUPABASE_URL / SUPABASE_ANON_KEY are blank.

const DEFAULT_SESSION_PATH: String = "user://supabase_session.json"
const SYNC_INTERVAL_SEC: float = 180.0
const MIN_IMMEDIATE_COOLDOWN_SEC: float = 2.0

var base_url: String = ""
var anon_key: String = ""
var session_path: String = DEFAULT_SESSION_PATH

var access_token: String = ""
var refresh_token: String = ""
var user_id: String = ""
var expires_at: int = 0
var display_name: String = "Slayer"
var status_text: String = "LOCAL_ONLY"
var last_sync_unix: int = 0
var leaderboard: Array = []

var _http: HTTPRequest
var _queue: Array[Dictionary] = []
var _current_req: Dictionary = {}
var _dirty: bool = false
var _pending_immediate: bool = false
var _sync_accum: float = 0.0
var _last_push_time: float = -999.0
var _initialized: bool = false
var _on_remote_save_cb: Callable = Callable()


func _ready() -> void:
	_http = HTTPRequest.new()
	_http.timeout = 12.0
	add_child(_http)
	_http.request_completed.connect(_on_request_completed)
	configure(AppConfig.get_supabase_url(), AppConfig.get_supabase_anon_key(), DEFAULT_SESSION_PATH)


func configure(url: String, key: String, sess_path: String = DEFAULT_SESSION_PATH) -> void:
	base_url = url.strip_edges().trim_suffix("/")
	anon_key = key.strip_edges()
	session_path = sess_path
	_queue.clear()
	_current_req.clear()
	access_token = ""
	refresh_token = ""
	user_id = ""
	expires_at = 0
	_dirty = false
	_pending_immediate = false
	_sync_accum = 0.0
	_initialized = true
	if is_enabled():
		_load_session()
		_set_status("READY")
	else:
		_set_status("LOCAL_ONLY")


func is_enabled() -> bool:
	return not base_url.is_empty() and not anon_key.is_empty()


func is_authenticated() -> bool:
	return not access_token.is_empty() and not user_id.is_empty()


func is_token_expired(buffer_sec: int = 60) -> bool:
	if access_token.is_empty():
		return true
	var now_sec: int = int(Time.get_unix_time_from_system())
	return expires_at > 0 and now_sec >= (expires_at - buffer_sec)


func is_busy() -> bool:
	return (not _current_req.is_empty()) or (not _queue.is_empty())


func set_remote_save_callback(cb: Callable) -> void:
	_on_remote_save_cb = cb


func _process(delta: float) -> void:
	if not _initialized or not is_enabled():
		return
	_sync_accum += delta
	var now_mono: float = Time.get_ticks_msec() / 1000.0
	if _pending_immediate and (now_mono - _last_push_time) >= MIN_IMMEDIATE_COOLDOWN_SEC and not is_busy():
		_pending_immediate = false
		_sync_accum = 0.0
		_flush_save_push()
	elif _dirty and _sync_accum >= SYNC_INTERVAL_SEC and not is_busy():
		_sync_accum = 0.0
		_flush_save_push()


func mark_dirty(_reason: String = "change", immediate: bool = false) -> void:
	if not is_enabled():
		return
	_dirty = true
	if immediate:
		_pending_immediate = true


func sync_now(state_dict: Dictionary, lb_entry: Dictionary) -> void:
	if not is_enabled():
		_set_status("LOCAL_ONLY")
		return
	_dirty = false
	_pending_immediate = false
	_sync_accum = 0.0
	_last_push_time = Time.get_ticks_msec() / 1000.0
	_ensure_auth_then({
		"op": "push_save",
		"state_dict": state_dict,
		"lb_entry": lb_entry,
	})


func pull_save() -> void:
	if not is_enabled():
		_set_status("LOCAL_ONLY")
		return
	_ensure_auth_then({ "op": "pull_save" })


func fetch_leaderboard(limit: int = 10) -> void:
	if not is_enabled():
		_set_status("LOCAL_ONLY")
		return
	var headers := PackedStringArray([
		"apikey: %s" % anon_key,
		"Authorization: Bearer %s" % (access_token if not access_token.is_empty() else anon_key),
	])
	var url := "%s/rest/v1/leaderboard_entries?select=display_name,max_stage_reached,level,bosses_defeated,updated_at&order=max_stage_reached.desc,level.desc,updated_at.asc&limit=%d" % [
		base_url,
		clampi(limit, 1, 50),
	]
	_enqueue({
		"op": "leaderboard",
		"method": HTTPClient.METHOD_GET,
		"url": url,
		"headers": headers,
		"body": "",
	})


func rpc_summon(kind: String, count: int, callback: Callable = Callable()) -> void:
	if not is_enabled():
		if callback.is_valid():
			callback.call({ "ok": false, "error": "LOCAL_ONLY" })
		return
	_ensure_auth_then({
		"op": "rpc_call",
		"rpc_name": "rpc_summon",
		"payload": { "p_kind": kind, "p_count": count },
		"flush_first": true,
		"callback": callback,
	})


func rpc_batch_combine(callback: Callable = Callable()) -> void:
	if not is_enabled():
		if callback.is_valid():
			callback.call({ "ok": false, "error": "LOCAL_ONLY" })
		return
	_ensure_auth_then({
		"op": "rpc_call",
		"rpc_name": "rpc_batch_combine",
		"payload": {},
		"flush_first": true,
		"callback": callback,
	})


func rpc_claim_offline_reward(callback: Callable = Callable()) -> void:
	if not is_enabled():
		if callback.is_valid():
			callback.call({ "ok": false, "error": "LOCAL_ONLY" })
		return
	_ensure_auth_then({
		"op": "rpc_call",
		"rpc_name": "rpc_claim_offline_reward",
		"payload": {},
		"flush_first": true,
		"callback": callback,
	})


func set_display_name(raw_name: String) -> void:
	display_name = _sanitize_display_name(raw_name)
	_save_session()


func clear_session() -> void:
	access_token = ""
	refresh_token = ""
	user_id = ""
	expires_at = 0
	if FileAccess.file_exists(session_path):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(session_path))
	if is_enabled():
		_set_status("SIGNED_OUT")


static func choose_newer_save(local_dict: Dictionary, remote_dict: Dictionary, has_local_file: bool) -> String:
	if remote_dict.is_empty():
		return "local"
	if not has_local_file:
		return "remote"
	var local_ts: int = int(local_dict.get("last_save_unix", 0))
	var remote_ts: int = int(remote_dict.get("last_save_unix", 0))
	if remote_ts > local_ts:
		return "remote"
	if local_ts > remote_ts:
		return "local"
	var local_stage: int = int(local_dict.get("max_stage_reached", 1))
	var remote_stage: int = int(remote_dict.get("max_stage_reached", 1))
	if remote_stage > local_stage:
		return "remote"
	return "equal"


func _flush_save_push() -> void:
	var sm: Node = get_node_or_null("/root/SaveManager")
	if sm == null:
		return
	var st: GameState = sm.get("state") as GameState
	if st == null:
		return
	sync_now(st.to_dict(), _build_lb_entry(st))


func _build_lb_entry(st: GameState) -> Dictionary:
	return {
		"user_id": user_id,
		"display_name": _sanitize_display_name(display_name),
		"max_stage_reached": maxi(1, st.max_stage_reached),
		"level": maxi(1, st.level),
		"bosses_defeated": maxi(0, st.bosses_defeated),
	}


func _sanitize_display_name(raw: String) -> String:
	var clean := raw.strip_edges()
	if clean.length() < 2:
		var suffix := user_id.left(4).to_upper() if not user_id.is_empty() else "0001"
		clean = "Slayer-%s" % suffix
	return clean.left(20)


func _ensure_auth_then(followup: Dictionary) -> void:
	if is_authenticated() and not is_token_expired():
		_enqueue_followup(followup)
		return
	if not refresh_token.is_empty():
		_set_status("AUTH...")
		_enqueue({
			"op": "auth_refresh",
			"method": HTTPClient.METHOD_POST,
			"url": "%s/auth/v1/token?grant_type=refresh_token" % base_url,
			"headers": PackedStringArray([
				"apikey: %s" % anon_key,
				"Content-Type: application/json",
			]),
			"body": JSON.stringify({ "refresh_token": refresh_token }),
			"followup": followup,
		})
	else:
		_set_status("AUTH...")
		_enqueue({
			"op": "auth_anon",
			"method": HTTPClient.METHOD_POST,
			"url": "%s/auth/v1/signup" % base_url,
			"headers": PackedStringArray([
				"apikey: %s" % anon_key,
				"Content-Type: application/json",
			]),
			"body": "{}",
			"followup": followup,
		})


func _enqueue_followup(followup: Dictionary) -> void:
	var op: String = str(followup.get("op", ""))
	if op == "push_save":
		var state_dict: Dictionary = followup["state_dict"] as Dictionary
		var lb_entry: Dictionary = followup["lb_entry"] as Dictionary
		lb_entry["user_id"] = user_id
		lb_entry["display_name"] = _sanitize_display_name(display_name)
		var headers := PackedStringArray([
			"apikey: %s" % anon_key,
			"Authorization: Bearer %s" % access_token,
			"Content-Type: application/json",
			"Prefer: resolution=merge-duplicates,return=minimal",
		])
		var save_payload := {
			"user_id": user_id,
			"save_version": GameState.SAVE_VERSION,
			"state_json": state_dict,
		}
		_set_status("SYNCING...")
		_enqueue({
			"op": "upsert_save",
			"method": HTTPClient.METHOD_POST,
			"url": "%s/rest/v1/player_saves?on_conflict=user_id" % base_url,
			"headers": headers,
			"body": JSON.stringify(save_payload),
		})
		_enqueue({
			"op": "upsert_lb",
			"method": HTTPClient.METHOD_POST,
			"url": "%s/rest/v1/leaderboard_entries?on_conflict=user_id" % base_url,
			"headers": headers,
			"body": JSON.stringify(lb_entry),
		})
	elif op == "pull_save":
		var headers := PackedStringArray([
			"apikey: %s" % anon_key,
			"Authorization: Bearer %s" % access_token,
		])
		_set_status("LOADING...")
		_enqueue({
			"op": "get_save",
			"method": HTTPClient.METHOD_GET,
			"url": "%s/rest/v1/player_saves?select=save_version,state_json,updated_at&user_id=eq.%s&limit=1" % [base_url, user_id],
			"headers": headers,
			"body": "",
		})
	elif op == "rpc_call":
		if bool(followup.get("flush_first", false)):
			var sm: Node = get_node_or_null("/root/SaveManager")
			var st: GameState = sm.get("state") as GameState if sm != null else null
			if st != null:
				_dirty = false
				_pending_immediate = false
				_sync_accum = 0.0
				_last_push_time = Time.get_ticks_msec() / 1000.0
				var upsert_headers := PackedStringArray([
					"apikey: %s" % anon_key,
					"Authorization: Bearer %s" % access_token,
					"Content-Type: application/json",
					"Prefer: resolution=merge-duplicates,return=minimal",
				])
				_enqueue({
					"op": "upsert_save",
					"method": HTTPClient.METHOD_POST,
					"url": "%s/rest/v1/player_saves?on_conflict=user_id" % base_url,
					"headers": upsert_headers,
					"body": JSON.stringify({
						"user_id": user_id,
						"save_version": GameState.SAVE_VERSION,
						"state_json": st.to_dict(),
					}),
				})
		var rpc_name: String = str(followup.get("rpc_name", ""))
		var payload: Dictionary = followup.get("payload", {}) as Dictionary
		var cb: Callable = followup.get("callback", Callable()) as Callable
		var rpc_headers := PackedStringArray([
			"apikey: %s" % anon_key,
			"Authorization: Bearer %s" % access_token,
			"Content-Type: application/json",
		])
		_set_status("SYNCING...")
		_enqueue({
			"op": "rpc",
			"rpc_name": rpc_name,
			"method": HTTPClient.METHOD_POST,
			"url": "%s/rest/v1/rpc/%s" % [base_url, rpc_name],
			"headers": rpc_headers,
			"body": JSON.stringify(payload),
			"callback": cb,
		})


func _enqueue(req: Dictionary) -> void:
	_queue.append(req)
	_pump_queue()


func _pump_queue() -> void:
	if not _current_req.is_empty() or _queue.is_empty() or _http == null:
		return
	_current_req = _queue.pop_front()
	var err: Error = _http.request(
		str(_current_req["url"]),
		_current_req["headers"] as PackedStringArray,
		int(_current_req["method"]),
		str(_current_req["body"])
	)
	if err != OK:
		var failed: Dictionary = _current_req
		_current_req = {}
		_set_status("SYNC ERR")
		_fail_request(failed, "REQUEST_ERR")
		_pump_queue()


func _fail_request(req: Dictionary, error: String) -> void:
	# Always answer RPC callers, otherwise the UI keeps waiting forever.
	var cb: Callable = Callable()
	if str(req.get("op", "")) == "rpc":
		cb = req.get("callback", Callable()) as Callable
	elif req.has("followup"):
		var fu: Dictionary = req["followup"] as Dictionary
		if str(fu.get("op", "")) == "rpc_call":
			cb = fu.get("callback", Callable()) as Callable
	if cb.is_valid():
		cb.call({ "ok": false, "error": error })


func _on_request_completed(result: int, code: int, _headers: PackedStringArray, body: PackedByteArray) -> void:
	var req := _current_req
	_current_req = {}
	var op: String = str(req.get("op", ""))
	var text: String = body.get_string_from_utf8()

	if result != HTTPRequest.RESULT_SUCCESS or code < 200 or code >= 300:
		var token_rejected: bool = result == HTTPRequest.RESULT_SUCCESS and (code == 400 or code == 401 or code == 403)
		if op == "auth_refresh" and req.has("followup") and token_rejected:
			# Only a refresh token the server rejects is dropped. Network errors and
			# 5xx keep the session so the player's cloud identity is never orphaned.
			clear_session()
			_ensure_auth_then(req["followup"] as Dictionary)
			_pump_queue()
			return
		_set_status("OFFLINE (%d)" % code if code > 0 else "OFFLINE")
		if op == "rpc":
			_fail_request(req, "HTTP_%d" % code if code > 0 else "OFFLINE")
		else:
			_fail_request(req, "AUTH_FAILED")
		_pump_queue()
		return

	if op == "auth_anon" or op == "auth_refresh":
		var parsed: Variant = JSON.parse_string(text)
		if parsed is Dictionary and parsed.has("access_token"):
			_apply_auth_response(parsed as Dictionary)
			if req.has("followup"):
				_enqueue_followup(req["followup"] as Dictionary)
		else:
			_set_status("AUTH ERR")
			_fail_request(req, "AUTH_FAILED")
	elif op == "upsert_save":
		last_sync_unix = int(Time.get_unix_time_from_system())
		_set_status("SYNCED")
	elif op == "upsert_lb":
		last_sync_unix = int(Time.get_unix_time_from_system())
		_set_status("SYNCED")
	elif op == "get_save":
		var parsed: Variant = JSON.parse_string(text)
		var remote_dict: Dictionary = {}
		if parsed is Array and not (parsed as Array).is_empty():
			var row: Variant = (parsed as Array)[0]
			if row is Dictionary and row.get("state_json", null) is Dictionary:
				remote_dict = row["state_json"] as Dictionary
		last_sync_unix = int(Time.get_unix_time_from_system())
		_set_status("SYNCED")
		if _on_remote_save_cb.is_valid():
			_on_remote_save_cb.call(remote_dict)
	elif op == "leaderboard":
		var parsed: Variant = JSON.parse_string(text)
		if parsed is Array:
			leaderboard = parsed as Array
			EventBus.leaderboard_updated.emit(leaderboard)
		if status_text == "READY" or status_text.begins_with("OFFLINE"):
			_set_status("SYNCED")
	elif op == "rpc":
		var parsed: Variant = JSON.parse_string(text)
		var resp: Dictionary = (parsed as Dictionary) if parsed is Dictionary else { "ok": false, "error": "BAD_JSON" }
		if bool(resp.get("ok", false)):
			apply_rpc_result(str(req.get("rpc_name", "")), resp)
		last_sync_unix = int(Time.get_unix_time_from_system())
		_set_status("SYNCED")
		var cb: Callable = req.get("callback", Callable()) as Callable
		if cb.is_valid():
			cb.call(resp)

	_pump_queue()


## Applies a successful RPC as a delta on the live local state instead of replacing it
## with `state_json`, so gold/EXP/kills earned while the request was in flight survive.
## The server rolled and validated; the local save stays the source of truth.
## `target` is for tests; by default the live SaveManager state is updated and saved.
func apply_rpc_result(rpc_name: String, resp: Dictionary, target: GameState = null) -> void:
	var sm: Node = get_node_or_null("/root/SaveManager")
	var st: GameState = target
	if st == null and sm != null:
		st = sm.get("state") as GameState
	if st == null:
		return
	var reason: String = "summon"
	match rpc_name:
		"rpc_summon":
			var kind: String = str(resp.get("kind", "weapon"))
			var count: int = int(resp.get("count", 0))
			var cost: BigNumber = BigNumber.from_dict(resp.get("cost", null))
			if cost.is_zero():
				cost = SummonSystem.get_weapon_cost(count) if kind == "weapon" else SummonSystem.get_skill_cost(count)
			st.diamonds = st.diamonds.sub_clamped(cost)
			var results: Variant = resp.get("results", {})
			if results is Dictionary:
				for id in (results as Dictionary).keys():
					var n: int = int(results[id])
					if kind == "weapon":
						st.add_weapon_copies(str(id), n)
					else:
						for _i in range(n):
							if not st.add_skill_copy(str(id)):
								resp["overflow_shards"] = int(resp.get("overflow_shards", 0)) + GameState.SKILL_OVERFLOW_SHARDS
			if kind == "weapon":
				st.weapon_summons += count
			else:
				st.skill_summons += count
		"rpc_batch_combine":
			reason = "combine"
			var local_res: Dictionary = EquipSystem.batch_combine(st)
			resp["auto_equipped_id"] = str(local_res.get("auto_equipped_id", ""))
		"rpc_claim_offline_reward":
			reason = "offline_claim"
			st.add_gold(BigNumber.from_dict(resp.get("gold", null)))
			st.add_shards(BigNumber.from_dict(resp.get("shards", null)))
			var lv_up: int = st.add_exp(BigNumber.from_dict(resp.get("exp", null)))
			if lv_up > 0:
				st.hero_hp = StatCalc.max_hp(st)
			st.last_offline_claim_unix = int(Time.get_unix_time_from_system())
			resp["levels_gained"] = lv_up
		_:
			return
	if target == null and sm != null:
		sm.call("save_game", "user://save.json", reason)


func _apply_auth_response(data: Dictionary) -> void:
	access_token = str(data.get("access_token", ""))
	refresh_token = str(data.get("refresh_token", refresh_token))
	var exp_in: int = int(data.get("expires_in", 3600))
	expires_at = int(Time.get_unix_time_from_system()) + exp_in
	var user_obj: Variant = data.get("user", {})
	if user_obj is Dictionary:
		user_id = str((user_obj as Dictionary).get("id", user_id))
	display_name = _sanitize_display_name(display_name)
	_save_session()


func _save_session() -> void:
	var fh: FileAccess = FileAccess.open(session_path, FileAccess.WRITE)
	if fh == null:
		return
	fh.store_string(JSON.stringify({
		"access_token": access_token,
		"refresh_token": refresh_token,
		"user_id": user_id,
		"expires_at": expires_at,
		"display_name": display_name,
	}, "\t"))
	fh.flush()


func _load_session() -> void:
	if not FileAccess.file_exists(session_path):
		return
	var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(session_path))
	if not (parsed is Dictionary):
		return
	var d: Dictionary = parsed as Dictionary
	access_token = str(d.get("access_token", ""))
	refresh_token = str(d.get("refresh_token", ""))
	user_id = str(d.get("user_id", ""))
	expires_at = int(d.get("expires_at", 0))
	display_name = str(d.get("display_name", "Slayer"))


func _set_status(text_val: String) -> void:
	status_text = text_val
	EventBus.cloud_status_changed.emit(status_text)
