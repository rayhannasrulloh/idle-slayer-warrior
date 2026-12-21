class_name BossController
extends RefCounted
## Tracks active stage boss encounter, 30-second countdown, and outcome checks.

var active_boss: EnemyActor = null
var time_limit: float = 30.0
var time_remaining: float = 0.0
var boss_name: String = "Stone Warden"


func start(boss_actor: EnemyActor, limit_sec: float) -> void:
	active_boss = boss_actor
	time_limit = maxf(1.0, limit_sec)
	time_remaining = time_limit
	boss_name = boss_actor.enemy_name if boss_actor != null else "Stone Warden"


func clear() -> void:
	active_boss = null
	time_remaining = 0.0


func tick(delta: float) -> String:
	# Returns: "ACTIVE", "VICTORY", or "TIMEOUT".
	if active_boss == null:
		return "TIMEOUT"
	if not active_boss.alive:
		return "VICTORY"
	time_remaining = maxf(0.0, time_remaining - delta)
	if time_remaining <= 0.0:
		return "TIMEOUT"
	return "ACTIVE"
