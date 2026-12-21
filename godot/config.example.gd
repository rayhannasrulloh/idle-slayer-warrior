class_name AppConfig
extends RefCounted
## Copy this file to `res://config.gd` to enable optional Supabase cloud sync.
## `res://config.gd` is gitignored so credentials are never committed.
## Leave SUPABASE_URL empty to run in offline LOCAL_ONLY mode (`user://save.json`).
##
## Security: Only use the public `anon` (publishable) key here.
## NEVER embed a `service_role` key in client builds.

const SUPABASE_URL: String = ""
const SUPABASE_ANON_KEY: String = ""


static func is_cloud_enabled() -> bool:
	return not SUPABASE_URL.strip_edges().is_empty() and not SUPABASE_ANON_KEY.strip_edges().is_empty()
