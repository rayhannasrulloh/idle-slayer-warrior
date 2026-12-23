class_name EnemyActor
extends Node2D
## Reusable pooled enemy/boss actor. Never instantiated or freed mid-combat.

var active: bool = false
var alive: bool = false
var is_boss: bool = false
var enemy_id: String = ""
var enemy_name: String = ""
var def: Dictionary = {}

var hp: BigNumber = BigNumber.zero()
var max_hp: BigNumber = BigNumber.one()
var atk: float = 0.0
var gold_reward: BigNumber = BigNumber.zero()
var exp_reward: BigNumber = BigNumber.zero()

## Mobs rush in this much faster than their data speed until they reach melee.
const APPROACH_SPEED_MULT: float = 1.8
const DEATH_SEC: float = 0.34

var speed: float = 36.0
var attack_range: float = 42.0
var attack_interval: float = 1.4
var attack_timer: float = 0.0
var brand_mult: float = 1.0  # extra damage taken while branded
var _brand_timer: float = 0.0

var _sprite: Sprite2D
var _hp_bg: ColorRect
var _hp_fill: ColorRect
var _anim_tag: String = "move"
var _anim_time: float = 0.0
var _flash_timer: float = 0.0
var _death_timer: float = 0.0
var _attack_anim_timer: float = 0.0
var _ready_for_release: bool = false
var _sprite_base: Vector2 = Vector2.ZERO
var _kick: float = 0.0  # visual-only knockback, never moves `position`


func _init() -> void:
	visible = false
	_sprite = Sprite2D.new()
	_sprite.centered = false
	add_child(_sprite)

	_hp_bg = ColorRect.new()
	_hp_bg.color = Color(0.078, 0.063, 0.122, 0.9)
	_hp_bg.size = Vector2(26, 4)
	_hp_bg.position = Vector2(-13, -36)
	add_child(_hp_bg)

	_hp_fill = ColorRect.new()
	_hp_fill.color = Color(0.82, 0.25, 0.27, 1.0)
	_hp_fill.size = Vector2(24, 2)
	_hp_fill.position = Vector2(1, 1)
	_hp_bg.add_child(_hp_fill)


func activate(
	enemy_def: Dictionary,
	tex: Texture2D,
	hp_val: BigNumber,
	atk_val: float,
	gold_val: BigNumber,
	exp_val: BigNumber,
	spawn_pos: Vector2
) -> void:
	def = enemy_def
	enemy_id = str(enemy_def.get("id", "slime"))
	enemy_name = str(enemy_def.get("name", "Monster"))
	is_boss = bool(enemy_def.get("is_boss", false))
	max_hp = hp_val.clone()
	hp = hp_val.clone()
	atk = atk_val
	gold_reward = gold_val.clone()
	exp_reward = exp_val.clone()
	speed = float(enemy_def.get("speed", 36.0))
	attack_range = float(enemy_def.get("attack_range", 42.0))
	attack_interval = float(enemy_def.get("attack_interval", 1.4))
	attack_timer = attack_interval * 0.65
	brand_mult = 1.0
	_brand_timer = 0.0

	var fw: float = float(enemy_def.get("frame_w", 48))
	var gy: float = float(enemy_def.get("ground_offset_y", 35))
	if tex != null:
		_sprite.texture = tex
	_sprite.hframes = int(enemy_def.get("hframes", 1))
	_sprite_base = Vector2(-fw * 0.5, -gy)
	_sprite.position = _sprite_base
	_sprite.modulate = Color.WHITE
	_kick = 0.0

	_hp_bg.visible = not is_boss
	_hp_bg.size = Vector2(26, 4)
	_hp_bg.position = Vector2(-13, -gy - 6.0)
	_hp_fill.color = Color(0.82, 0.25, 0.27, 1.0)
	_update_hp_bar()

	position = spawn_pos
	active = true
	alive = true
	_ready_for_release = false
	_flash_timer = 0.0
	_death_timer = 0.0
	_attack_anim_timer = 0.0
	_play_tag("move")
	visible = true


func reset_for_pool() -> void:
	active = false
	alive = false
	is_boss = false
	_ready_for_release = false
	visible = false
	_sprite.modulate = Color.WHITE


func take_damage(amount: BigNumber) -> bool:
	if not alive:
		return false
	hp = hp.sub_clamped(amount)
	_flash_timer = 0.08
	_kick = 0.0 if GameSettings.reduce_motion else (2.0 if is_boss else 5.0)
	_update_hp_bar()
	if hp.is_zero():
		alive = false
		_death_timer = DEATH_SEC
		_hp_bg.visible = false
		_play_tag("dead")
		return true
	return false


func apply_brand(bonus: float, duration: float) -> void:
	brand_mult = 1.0 + bonus
	_brand_timer = duration


## Pushes the next attack back. Repeated chills do not add up beyond one interval.
func chill(sec: float) -> void:
	attack_timer = minf(attack_interval + sec, attack_timer + sec)


func is_ready_for_release() -> bool:
	return _ready_for_release


func step(delta: float, hero_x: float) -> float:
	# Returns melee damage dealt to hero on this tick (0.0 if none).
	if not active:
		return 0.0

	if _flash_timer > 0.0:
		_flash_timer -= delta
		_sprite.modulate = Color(2.2, 2.2, 2.2, 1.0) if _flash_timer > 0.0 else Color.WHITE

	if _brand_timer > 0.0:
		_brand_timer -= delta
		if _brand_timer <= 0.0:
			brand_mult = 1.0

	_advance_anim(delta)
	_kick = maxf(0.0, _kick - delta * 40.0)
	var hop: float = 0.0
	var slide: float = 0.0
	if not alive and not GameSettings.reduce_motion:
		# Small knock-up arc on death: reads as a hit, not a fade.
		var t: float = 1.0 - clampf(_death_timer / DEATH_SEC, 0.0, 1.0)
		slide = 14.0 * t
		if not is_boss:
			hop = -sin(t * PI) * 10.0
	_sprite.position = _sprite_base + Vector2(_kick + slide, hop)

	if not alive:
		_death_timer -= delta
		if _death_timer <= 0.16:
			var a: float = clampf(_death_timer / 0.16, 0.0, 1.0)
			_sprite.modulate = Color(1.0, 1.0, 1.0, a)
		if _death_timer <= 0.0:
			_ready_for_release = true
		return 0.0

	if _attack_anim_timer > 0.0:
		_attack_anim_timer -= delta
		if _attack_anim_timer <= 0.0:
			_play_tag("idle")

	var dist: float = position.x - hero_x
	if dist > attack_range:
		position.x = maxf(hero_x + attack_range, position.x - speed * APPROACH_SPEED_MULT * delta)
		if _anim_tag != "move":
			_play_tag("move")
		return 0.0

	# In melee range
	attack_timer -= delta
	if attack_timer <= 0.0:
		attack_timer = attack_interval
		_attack_anim_timer = 0.30
		_play_tag("attack")
		return atk
	elif _attack_anim_timer <= 0.0 and _anim_tag != "idle":
		_play_tag("idle")
	return 0.0


func get_hit_center() -> Vector2:
	var h: float = 42.0 if is_boss else 14.0
	return Vector2(position.x, position.y - h)


func _update_hp_bar() -> void:
	if max_hp.is_zero():
		_hp_fill.size.x = 0.0
		return
	var ratio: float = clampf(hp.div(max_hp).to_float(), 0.0, 1.0)
	_hp_fill.size.x = 24.0 * ratio


func _play_tag(tag_name: String) -> void:
	if _anim_tag == tag_name:
		return
	_anim_tag = tag_name
	_anim_time = 0.0
	_advance_anim(0.0)


func _advance_anim(delta: float) -> void:
	_anim_time += delta
	var tags: Dictionary = def.get("tags", {})
	var t: Dictionary = tags.get(_anim_tag, {})
	if t.is_empty():
		return
	var f0: int = int(t.get("from", 0))
	var f1: int = int(t.get("to", f0))
	var fps: float = float(t.get("fps", 6.0))
	var count: int = maxi(1, f1 - f0 + 1)
	var offset: int = int(floor(_anim_time * fps))
	if _anim_tag == "dead" or _anim_tag == "attack":
		offset = mini(offset, count - 1)
	else:
		offset = offset % count
	_sprite.frame = f0 + offset
