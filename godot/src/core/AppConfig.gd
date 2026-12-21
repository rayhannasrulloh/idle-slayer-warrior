class_name AppConfig
extends RefCounted
## Runtime config loader reading optional gitignored `res://config.gd` safely.
## Avoids duplicate `class_name` errors when users copy `config.example.gd` -> `config.gd`.

static var _loaded: bool = false
static var _supabase_url: String = ""
static var _supabase_anon_key: String = ""


static func _ensure_loaded() -> void:
	if _loaded:
		return
	_loaded = true
	if ResourceLoader.exists("res://config.gd"):
		var scr: GDScript = load("res://config.gd") as GDScript
		if scr != null:
			var cmap: Dictionary = scr.get_script_constant_map()
			_supabase_url = str(cmap.get("SUPABASE_URL", "")).strip_edges().trim_suffix("/")
			_supabase_anon_key = str(cmap.get("SUPABASE_ANON_KEY", "")).strip_edges()


static func get_supabase_url() -> String:
	_ensure_loaded()
	return _supabase_url


static func get_supabase_anon_key() -> String:
	_ensure_loaded()
	return _supabase_anon_key


static func is_cloud_enabled() -> bool:
	return not get_supabase_url().is_empty() and not get_supabase_anon_key().is_empty()
