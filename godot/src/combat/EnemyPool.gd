class_name EnemyPool
extends Node2D
## Fixed-size object pool of EnemyActor nodes (zero instantiate/queue_free per hit).

const DEFAULT_CAPACITY: int = 16

var _pool: Array[EnemyActor] = []
var _tex_cache: Dictionary = {}


func _ready() -> void:
	ensure_initialized(DEFAULT_CAPACITY)


func ensure_initialized(capacity: int = DEFAULT_CAPACITY) -> void:
	if not _pool.is_empty():
		return
	for _i in range(capacity):
		var actor := EnemyActor.new()
		actor.reset_for_pool()
		add_child(actor)
		_pool.append(actor)


func spawn(
	enemy_id: String,
	hp_val: BigNumber,
	atk_val: float,
	gold_val: BigNumber,
	exp_val: BigNumber,
	spawn_pos: Vector2
) -> EnemyActor:
	ensure_initialized()
	var def: Dictionary = GameData.get_enemy(enemy_id)
	if def.is_empty():
		return null
	var actor: EnemyActor = null
	for candidate in _pool:
		if not candidate.active:
			actor = candidate
			break
	if actor == null:
		return null
	var tex: Texture2D = _get_texture(str(def.get("sprite", "")))
	actor.activate(def, tex, hp_val, atk_val, gold_val, exp_val, spawn_pos)
	return actor


func release(actor: EnemyActor) -> void:
	if actor != null:
		actor.reset_for_pool()


func release_all() -> void:
	for actor in _pool:
		actor.reset_for_pool()


func get_active_living() -> Array[EnemyActor]:
	var out: Array[EnemyActor] = []
	for actor in _pool:
		if actor.active and actor.alive:
			out.append(actor)
	out.sort_custom(func(a: EnemyActor, b: EnemyActor) -> bool: return a.position.x < b.position.x)
	return out


func get_all_active() -> Array[EnemyActor]:
	var out: Array[EnemyActor] = []
	for actor in _pool:
		if actor.active:
			out.append(actor)
	return out


func get_pool_capacity() -> int:
	return _pool.size()


func _get_texture(path: String) -> Texture2D:
	if path.is_empty():
		return null
	if _tex_cache.has(path):
		return _tex_cache[path] as Texture2D
	var tex := load(path) as Texture2D
	_tex_cache[path] = tex
	return tex
