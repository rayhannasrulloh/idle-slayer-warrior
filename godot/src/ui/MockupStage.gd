class_name MockupStage
extends Control
## Phase 0/1 visual verification mockup inside the 360x290 combat viewport.
## Drives seamless parallax scrolling, Aseprite sprite sheet playback, and
## separated weapon_anchor attachment directly from `hero_anchors.json`.

const ANCHOR_PATH := "res://assets/sprites/hero/hero_anchors.json"
const WEAPON_PATHS := [
	"res://assets/sprites/weapons/weapon_common.png",
	"res://assets/sprites/weapons/weapon_uncommon.png",
	"res://assets/sprites/weapons/weapon_rare.png",
	"res://assets/sprites/weapons/weapon_epic.png",
	"res://assets/sprites/weapons/weapon_legendary.png",
	"res://assets/sprites/weapons/weapon_mythic.png",
]

@onready var layer_mtn: TextureRect = $ParallaxMountains
@onready var layer_trees: TextureRect = $ParallaxTrees
@onready var layer_ground: TextureRect = $ParallaxGround
@onready var hero_sprite: Sprite2D = $HeroRoot/HeroSprite
@onready var weapon_pivot: Node2D = $HeroRoot/WeaponPivot
@onready var weapon_sprite: Sprite2D = $HeroRoot/WeaponPivot/WeaponSprite
@onready var slime_sprite: Sprite2D = $SlimeSprite
@onready var goblin_sprite: Sprite2D = $GoblinSprite
@onready var boss_sprite: Sprite2D = $BossSprite
@onready var vfx_slash: Sprite2D = $VfxSlash

var _hero_frames: Array = []
var _grip: Vector2 = Vector2(5, 8)
var _time: float = 0.0
var _hero_idx: int = 0
var _hero_accum: float = 0.0
var _weapon_idx: int = 5 # Start showcasing Mythic Astral Starbreaker


func _ready() -> void:
	_load_hero_anchors()
	_apply_weapon(_weapon_idx)
	_sync_hero_frame(0)


func cycle_weapon() -> void:
	_weapon_idx = (_weapon_idx + 1) % WEAPON_PATHS.size()
	_apply_weapon(_weapon_idx)


func _load_hero_anchors() -> void:
	if not FileAccess.file_exists(ANCHOR_PATH):
		return
	var text := FileAccess.get_file_as_string(ANCHOR_PATH)
	var parsed: Variant = JSON.parse_string(text)
	if parsed is Dictionary:
		_hero_frames = parsed.get("frames", [])
		var g: Dictionary = parsed.get("weapon_grip", {"x": 5, "y": 8})
		_grip = Vector2(float(g.get("x", 5)), float(g.get("y", 8)))


func _apply_weapon(idx: int) -> void:
	var tex := load(WEAPON_PATHS[idx]) as Texture2D
	if tex != null:
		weapon_sprite.texture = tex
		weapon_sprite.centered = false
		weapon_sprite.offset = -_grip


func _sync_hero_frame(idx: int) -> void:
	if _hero_frames.is_empty():
		return
	var f: Dictionary = _hero_frames[idx % _hero_frames.size()]
	var frame_no: int = int(f.get("frame", idx))
	hero_sprite.frame = frame_no
	# Hero sprite is centered=false positioned at (-24, -43) relative to HeroRoot (ground feet).
	var ax: float = float(f.get("x", 30)) - 24.0
	var ay: float = float(f.get("y", 29)) - 43.0
	weapon_pivot.position = Vector2(ax, ay)
	weapon_pivot.rotation_degrees = float(f.get("angle_deg", -18.0))


func _process(delta: float) -> void:
	_time += delta

	# Seamless horizontal parallax scroll on secondary copies via shader/position offset
	_scroll_strip(layer_mtn, 6.0)
	_scroll_strip(layer_trees, 18.0)
	_scroll_strip(layer_ground, 42.0)

	# Demo loop: idle (0..3) + attack_1 (8..11) + attack_2 (12..15)
	var demo_seq: Array[int] = [0, 1, 2, 3, 4, 5, 6, 7, 8, 9, 10, 11, 12, 13, 14, 15]
	if not _hero_frames.is_empty():
		var cur_frame_id: int = demo_seq[_hero_idx]
		var dur: float = float(_hero_frames[cur_frame_id].get("duration_ms", 120)) / 1000.0
		_hero_accum += delta
		if _hero_accum >= dur:
			_hero_accum -= dur
			_hero_idx = (_hero_idx + 1) % demo_seq.size()
			_sync_hero_frame(demo_seq[_hero_idx])

		# Show tinted ember slash arc on attack cleave frames!
		if cur_frame_id == 10 or cur_frame_id == 11:
			vfx_slash.visible = true
			vfx_slash.frame = 1 if cur_frame_id == 10 else 2
			vfx_slash.modulate = Color(1.0, 0.55, 0.25, 0.95)
		elif cur_frame_id == 13 or cur_frame_id == 14:
			vfx_slash.visible = true
			vfx_slash.frame = 2 if cur_frame_id == 13 else 3
			vfx_slash.modulate = Color(0.45, 0.85, 1.0, 0.95)
		else:
			vfx_slash.visible = false

	# Animate enemies & boss
	slime_sprite.frame = int(_time * 5.0) % 2
	goblin_sprite.frame = int(_time * 5.0) % 2
	boss_sprite.frame = int(_time * 5.0) % 4


func _scroll_strip(node: TextureRect, speed: float) -> void:
	if node == null:
		return
	var offset: float = fmod(_time * speed, 360.0)
	node.position.x = -floorf(offset)
