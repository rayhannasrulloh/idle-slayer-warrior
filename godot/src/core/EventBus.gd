extends Node
## Global signal bus decoupling CombatLoop, GameState, SaveManager, and UI.

signal currency_changed
signal vitals_changed(hp: float, max_hp: float, mp: float, max_mp: float)
signal exp_changed(level: int, exp_cur: BigNumber, exp_req: BigNumber)
signal stage_changed(stage: int, zone_name: String)
signal wave_progress_changed(kills: int, quota: int)
signal mode_changed(mode: String)
signal boss_timer_changed(remaining: float, total: float)
signal boss_hp_changed(hp: BigNumber, max_hp: BigNumber, boss_name: String)
signal skill_state_changed(slot_idx: int, progress: float, max_val: float, is_strike: bool, ready: bool)
signal stats_changed
signal equipment_changed
signal skills_changed
signal quests_changed
signal toast_message(text: String)
signal mob_killed(streak: int)
signal rift_finished(week: int, layers: int)
signal save_completed
## Emitted after the whole GameState was replaced (e.g. a newer cloud save won).
signal state_reloaded
signal cloud_status_changed(status_text: String)
signal leaderboard_updated(entries: Array)
