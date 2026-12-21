extends Node
## Lightweight pooled retro SFX & loopable BGM manager (Autoload `AudioManager`).
## Safe for headless tests, Single-Thread Web (autoplay gesture), and Android.

const AUDIO_CFG_PATH: String = "user://audio.cfg"
const SFX_POOL_SIZE: int = 8
const SFX_PATHS := {
	"hit":        "res://assets/audio/sfx_hit.wav",
	"crit":       "res://assets/audio/sfx_crit.wav",
	"skill":      "res://assets/audio/sfx_skill.wav",
	"die":        "res://assets/audio/sfx_die.wav",
	"click":      "res://assets/audio/sfx_click.wav",
	"boss_horn":  "res://assets/audio/sfx_boss_horn.wav",
	"boss_clear": "res://assets/audio/sfx_boss_clear.wav",
	"level_up":   "res://assets/audio/sfx_level_up.wav",
	"summon":     "res://assets/audio/sfx_summon.wav",
	"combine":    "res://assets/audio/sfx_combine.wav",
}
const BGM_DIR: String = "res://assets/audio/"
const DEFAULT_BGM: String = "bgm_meadow"
const BGM_VOLUME_DB: float = -12.0
const BGM_SILENT_DB: float = -40.0
const BGM_CROSSFADE_SEC: float = 0.8

var sfx_enabled: bool = true
var bgm_enabled: bool = true

var _streams: Dictionary = {}
var _sfx_players: Array[AudioStreamPlayer] = []
## Two players for crossfading; `_bgm_player` is always the active one.
var _bgm_player: AudioStreamPlayer
var _bgm_fade_player: AudioStreamPlayer
var _bgm_streams: Dictionary = {}
var _bgm_tween: Tween
var current_bgm: String = ""
var _next_idx: int = 0
var _last_play_ms: Dictionary = {}


func _ready() -> void:
	_load_prefs()
	if DisplayServer.get_name() == "headless":
		return
	_init_players()
	_preload_streams()
	_apply_bgm()


func _init_players() -> void:
	_bgm_player = AudioStreamPlayer.new()
	_bgm_player.volume_db = BGM_VOLUME_DB
	add_child(_bgm_player)
	_bgm_fade_player = AudioStreamPlayer.new()
	_bgm_fade_player.volume_db = BGM_SILENT_DB
	add_child(_bgm_fade_player)

	for _i in range(SFX_POOL_SIZE):
		var p := AudioStreamPlayer.new()
		p.volume_db = -8.0
		add_child(p)
		_sfx_players.append(p)


func _preload_streams() -> void:
	for k in SFX_PATHS.keys():
		var path: String = str(SFX_PATHS[k])
		if ResourceLoader.exists(path):
			_streams[k] = load(path) as AudioStream
	if _bgm_player != null:
		var bgm: AudioStream = _get_bgm_stream(DEFAULT_BGM)
		if bgm != null:
			_bgm_player.stream = bgm
			current_bgm = DEFAULT_BGM


## Loads (and caches) a looping BGM stream by id, e.g. "bgm_frostfang".
func _get_bgm_stream(bgm_id: String) -> AudioStream:
	if _bgm_streams.has(bgm_id):
		return _bgm_streams[bgm_id] as AudioStream
	var path: String = BGM_DIR + bgm_id + ".wav"
	if not ResourceLoader.exists(path):
		return null
	var bgm := load(path) as AudioStream
	if bgm is AudioStreamWAV:
		var wav := bgm as AudioStreamWAV
		wav.loop_mode = AudioStreamWAV.LOOP_FORWARD
		wav.loop_begin = 0
		# Derive the frame count from duration: `data` holds compressed bytes for
		# QOA / IMA-ADPCM imports, so dividing its size by sample width is wrong.
		wav.loop_end = int(round(wav.get_length() * float(wav.mix_rate)))
	_bgm_streams[bgm_id] = bgm
	return bgm


## Switches to the BGM of the zone containing `stage`, crossfading if it changed.
func play_stage_bgm(stage: int) -> void:
	var zone: Dictionary = GameData.get_zone_for_stage(stage)
	play_bgm(str(zone.get("bgm", DEFAULT_BGM)))


func play_bgm(bgm_id: String) -> void:
	if bgm_id == current_bgm or _bgm_player == null:
		return
	var stream: AudioStream = _get_bgm_stream(bgm_id)
	if stream == null:
		return
	current_bgm = bgm_id
	if _bgm_tween != null and _bgm_tween.is_valid():
		_bgm_tween.kill()
	# Swap roles: the old track fades out on the spare player.
	var old_player: AudioStreamPlayer = _bgm_player
	_bgm_player = _bgm_fade_player
	_bgm_fade_player = old_player
	_bgm_player.stream = stream
	if not bgm_enabled:
		_bgm_fade_player.stop()
		_bgm_player.volume_db = BGM_VOLUME_DB
		return
	if not _bgm_fade_player.playing:
		# Nothing audible to fade from (e.g. before the first web gesture).
		_bgm_player.volume_db = BGM_VOLUME_DB
		_bgm_player.play()
		return
	_bgm_player.volume_db = BGM_SILENT_DB
	_bgm_player.play()
	_bgm_tween = create_tween().set_parallel(true)
	_bgm_tween.tween_property(_bgm_player, "volume_db", BGM_VOLUME_DB, BGM_CROSSFADE_SEC)
	_bgm_tween.tween_property(_bgm_fade_player, "volume_db", BGM_SILENT_DB, BGM_CROSSFADE_SEC)
	_bgm_tween.chain().tween_callback(_bgm_fade_player.stop)


func _input(event: InputEvent) -> void:
	# Web browsers block audio autoplay until the first user gesture.
	if bgm_enabled and _bgm_player != null and not _bgm_player.playing and _bgm_player.stream != null:
		if event is InputEventMouseButton or event is InputEventScreenTouch or event is InputEventKey:
			_bgm_player.play()


func play_sfx(sfx_name: String, min_interval_ms: int = 45) -> void:
	if not sfx_enabled or _sfx_players.is_empty():
		return
	var stream: AudioStream = _streams.get(sfx_name, null) as AudioStream
	if stream == null:
		return
	var now_ms: int = Time.get_ticks_msec()
	var prev_ms: int = int(_last_play_ms.get(sfx_name, -9999))
	if (now_ms - prev_ms) < min_interval_ms:
		return
	_last_play_ms[sfx_name] = now_ms

	var p: AudioStreamPlayer = _sfx_players[_next_idx % _sfx_players.size()]
	_next_idx += 1
	p.stream = stream
	p.pitch_scale = randf_range(0.95, 1.05) if (sfx_name == "hit" or sfx_name == "die") else 1.0
	p.play()


func toggle_sfx() -> bool:
	sfx_enabled = not sfx_enabled
	_save_prefs()
	if sfx_enabled:
		play_sfx("click", 0)
	return sfx_enabled


func toggle_bgm() -> bool:
	bgm_enabled = not bgm_enabled
	_save_prefs()
	_apply_bgm()
	return bgm_enabled


func _apply_bgm() -> void:
	if _bgm_player == null or _bgm_player.stream == null:
		return
	if bgm_enabled:
		if not _bgm_player.playing:
			_bgm_player.play()
	else:
		if _bgm_tween != null and _bgm_tween.is_valid():
			_bgm_tween.kill()
		_bgm_player.stop()
		_bgm_player.volume_db = BGM_VOLUME_DB
		if _bgm_fade_player != null:
			_bgm_fade_player.stop()


func _load_prefs() -> void:
	var cf := ConfigFile.new()
	if cf.load(AUDIO_CFG_PATH) == OK:
		sfx_enabled = bool(cf.get_value("audio", "sfx_enabled", true))
		bgm_enabled = bool(cf.get_value("audio", "bgm_enabled", true))


func _save_prefs() -> void:
	var cf := ConfigFile.new()
	cf.set_value("audio", "sfx_enabled", sfx_enabled)
	cf.set_value("audio", "bgm_enabled", bgm_enabled)
	cf.save(AUDIO_CFG_PATH)
